part of '../app_controller.dart';

/// Profil et préférences : langue, thème, verrou, économie de données, consentements, notifications.
mixin _PreferencesMixin on _AppControllerBase {
  /// Build 49 : toute préférence `en` (snapshot ou profil distant) redevient
  /// `fr`. `switchLanguage` n'est pas touché — le test de parité s'en sert.
  @override
  void _clampShippedLocale() {
    localeCode = canonicalAppLocale(localeCode);
    final p = profile;
    if (p == null) return;
    final shipped = canonicalAppLocale(p.preferredLanguage);
    if (p.preferredLanguage != shipped) {
      profile = p.copyWith(preferredLanguage: shipped);
    }
    localeCode = shipped;
  }

  /// Re-render every `.tr` string in [localeCode]. Guarded so it is a no-op in
  /// pure unit tests (no live GetMaterialApp), where forcing a frame asserts.
  @override
  void _applyLocaleToUi() {
    if (Get.context == null) return;
    // Ne RIEN faire quand la langue n'a pas changé.
    //
    // `Get.updateLocale` déclenche un `forceAppUpdate`, c'est-à-dire un
    // réassemblage complet de l'application. L'appeler à la fin de l'onboarding
    // — où l'immense majorité des utilisateurs garde le français — reconstruisait
    // tout l'arbre pour rien, en plein milieu de l'envoi du profil.
    //
    // C'est aussi ce qui rendait l'état occupé de « Créer mon compte »
    // intestable : le réassemblage laisse l'ordonnanceur hors de son état de
    // repos, et la frame suivante du test échoue sur
    // `schedulerPhase == SchedulerPhase.idle`. Un correctif qu'on ne peut pas
    // mesurer n'est pas un correctif.
    if (Get.locale?.toString() == Locale(localeCode).toString()) return;
    Get.updateLocale(Locale(localeCode));
  }

  void switchLanguage(String newLocaleCode) {
    localeCode = newLocaleCode;
    _applyLocaleToUi();
    final p = profile;
    if (p != null) {
      profile = p.copyWith(preferredLanguage: newLocaleCode);
    }
    _profileNeedsPush = true;
    unawaited(_pushProfileUpdate());
    _persist();
    update();
  }

  void toggleAppLock(bool enable) {
    isAppLockEnabled = enable;
    _repository.saveSnapshot(_snapshot);
    update();
  }

  void toggleDataSaver(bool enable) {
    dataSaverEnabled = enable;
    _repository.saveSnapshot(_snapshot);
    update();
  }

  /// Profile switch: [allowed] true = analytics + session replay ON. Persists
  /// the inverse ([analyticsOptOut]) and flips Firebase + PostHog collection at
  /// runtime immediately (no restart needed). Applied again on every boot from
  /// the persisted flag ([applyAnalyticsConsent]).
  void setAnalyticsAllowed(bool allowed) {
    analyticsConsentDecided = true;
    analyticsOptOut = !allowed;
    _repository.saveSnapshot(_snapshot);
    unawaited(AnalyticsService.instance.setCollectionEnabled(allowed));
    update();
  }

  /// Re-applies the persisted analytics consent to the SDKs. Called at boot,
  /// after [hydrate], so a prior opt-out survives restarts.
  void applyAnalyticsConsent() {
    unawaited(AnalyticsService.instance.setCollectionEnabled(!analyticsOptOut));
  }

  void setThemeMode(ThemeMode mode) {
    themeMode = mode;
    _persist();
    update();
    AnalyticsService.instance.logThemeToggled(mode == ThemeMode.dark);
  }

  Future<void> updateProfile(UserProfile newProfile) async {
    // Tout consentement que ce geste change part au prochain PATCH, et lui
    // seul (F24). Les appelants partent tous de `profile.copyWith(...)` : la
    // différence est exactement ce que l'élève vient de toucher.
    _pendingConsentKeys
        .addAll(ProfileConsentFields.changed(profile, newProfile));
    profile = newProfile;
    _profileNeedsPush = true;
    _persist();
    update();
    // Plus rien à pousser côté push : le ciblage (niveau, pays visé) se calcule
    // sur le serveur, à partir du profil que `_pushProfileUpdate` lui envoie.
    await _pushProfileUpdate();
  }

  /// Profile switch: opt in/out of the scholarship newsletter. The backend
  /// stamps the consent timestamp on the opt-in transition and syncs Mautic.
  void setNewsletterOptIn(bool optIn) {
    final current = profile;
    if (current == null) return;
    unawaited(
        updateProfile(current.copyWith(wantsScholarshipNewsletter: optIn)));
  }

  /// « Recevoir par e-mail les nouvelles et offres de KPB » (correctifs 57).
  /// Le serveur horodate le consentement au passage à `true`. Sans effet tant
  /// que le serveur n'a pas annoncé le champ ([UserProfile.serverKnowsPromotions]).
  void setPromotionsEmailOptIn(bool optIn) {
    final current = profile;
    if (current == null || !current.serverKnowsPromotions) return;
    unawaited(updateProfile(current.copyWith(promotionsEmailOptIn: optIn)));
  }

  /// « Recevoir par notification les nouvelles et offres de KPB » (chantier
  /// juridique 57, App Store 4.5.4) : opt-in explicite, jamais coché à la
  /// place de l'élève. Le serveur horodate le consentement au passage à
  /// `true`. Accepter retire aussi la coupure `kpb_promotions` (sinon le oui
  /// resterait sans effet) ; refuser retire l'opt-in. Sans effet tant que le
  /// serveur n'a pas annoncé le champ ([UserProfile.serverKnowsPromotionsPush]).
  void setPromotionsPushOptIn(bool optIn) {
    final current = profile;
    if (current == null || !current.serverKnowsPromotionsPush) return;
    unawaited(updateProfile(current.copyWith(
      promotionsPushOptIn: optIn,
      disabledNotificationTypes: optIn
          ? applyOptOut(
              current.disabledNotificationTypes,
              NotificationOptOutType.kpbPromotions,
              optOut: false,
            )
          : null,
    )));
  }

  /// KPB-169: opt out of (or back into) ONE recurring notification family.
  /// Persisted via the profile PATCH; the other families are untouched, and a
  /// key this build doesn't know about is preserved rather than cleared.
  void setNotificationTypeOptOut(String type, bool optOut) {
    final current = profile;
    if (current == null) return;
    final next = applyOptOut(
      current.disabledNotificationTypes,
      type,
      optOut: optOut,
    );
    unawaited(updateProfile(current.copyWith(disabledNotificationTypes: next)));
  }

  bool get _aiConsentPending =>
      _pendingConsentKeys.contains(ProfileConsentFields.aiConsent);

  /// Fait partir l'accord donné à KPB Intelligence, s'il attend encore : tant
  /// que le serveur ne l'a pas, il refuse toute demande à l'IA. Rejoint un envoi
  /// en cours au lieu d'en lancer un second. Lève ce qui arrête l'envoi.
  ///
  /// L'élève attend une réponse : on essaie même si l'app se croit hors ligne.
  /// Après une coupure, elle le croit encore jusqu'à trente secondes.
  Future<void> deliverPendingAiConsent() async {
    if (!_aiConsentPending) return;
    await _profilePushInFlight;
    if (!_aiConsentPending) return;
    final error = await _pushProfileUpdate(evenOffline: true);
    if (error == null) return;
    // Sans réponse, c'est la connexion, quel que soit le délai dépassé : les
    // outils liraient sinon « La génération prend plus de temps que prévu »,
    // alors que rien n'est parti à l'IA.
    throw error is DioException && error.response == null
        ? error.copyWith(type: DioExceptionType.connectionError)
        : error;
  }

  /// Rend ce qui a arrêté l'envoi ; `null` s'il est arrivé, ou s'il n'y avait
  /// rien à tenter (hors ligne, pas de session).
  @override
  Future<Object?> _pushProfileUpdate({bool evenOffline = false}) {
    final push = _pushProfileUpdateNow(evenOffline: evenOffline);
    _profilePushInFlight = push;
    return push.whenComplete(() {
      if (identical(_profilePushInFlight, push)) _profilePushInFlight = null;
    });
  }

  Future<Object?> _pushProfileUpdateNow({required bool evenOffline}) async {
    if (!AppConfig.enableRemoteSync) {
      _profileNeedsPush = false;
      return null;
    }
    if (profile == null) return null;
    // Après une déconnexion, ni drapeau ni snapshot réécrits : un
    // `_profileNeedsPush` remis à vrai empêchait le compte suivant de lire son
    // propre profil à la synchro.
    final generation = _sessionGeneration;
    final hasAuth = await _apiClient.hasAuthSession();
    if (_isStaleSession(generation)) return null;
    if (!hasAuth) {
      _profileNeedsPush = false;
      _persist();
      return null;
    }
    if (!evenOffline && !ConnectivityService.instance.isOnline) {
      _profileNeedsPush = true;
      _persist();
      return null;
    }
    try {
      final sent = profile!;
      // Valeurs des consentements en attente telles qu'envoyées : un geste
      // fait PENDANT la requête (valeur changée depuis) reste en attente.
      final sentConsents = <String, Object?>{
        for (final key in _pendingConsentKeys)
          key: ProfileConsentFields.valueOf(sent, key),
      };
      await _apiClient.updateProfile(_userProfilePayload(sent));
      if (_isStaleSession(generation)) return null;
      _pendingConsentKeys.removeWhere((key) =>
          sentConsents.containsKey(key) &&
          ProfileConsentFields.same(
              sentConsents[key], ProfileConsentFields.valueOf(profile, key)));
      _profileNeedsPush = false;
      _persist();
      return null;
    } catch (e, s) {
      safeRecordError(
        e,
        s,
        reason: 'pushProfileUpdate',
        domain: CrashlyticsObsDomain.profile,
        operation: 'push_profile_update',
      );
      if (_isStaleSession(generation)) return null;
      _profileNeedsPush = true;
      _persist();
      return e;
    }
  }

  /// Le profil à appliquer quand le serveur répond : SA valeur fait foi pour
  /// chaque consentement, sauf ceux que l'élève vient de changer ici et que le
  /// serveur n'a pas encore accusés (F24).
  @override
  UserProfile _withPendingConsents(UserProfile fromServer) =>
      ProfileConsentFields.carryOver(
          fromServer, profile, _pendingConsentKeys.toList());

  /// Corps du PATCH `/profiles/me`.
  ///
  /// Les consentements ([ProfileConsentFields]) n'y figurent QUE s'ils sont en
  /// attente (geste de l'élève sur cet appareil). Les renvoyer à chaque synchro
  /// annulait un désabonnement fait par le lien de l'e-mail ou sur un autre
  /// téléphone, et le serveur horodatait un faux consentement (audit 57, F24).
  /// [allConsents] : export local des données, où tout doit figurer.
  @override
  Map<String, dynamic> _userProfilePayload(UserProfile profile,
      {bool allConsents = false}) {
    bool sends(String key) => allConsents || _pendingConsentKeys.contains(key);
    return <String, dynamic>{
      'fullName': profile.fullName,
      // Pas d'`email` : c'est l'identité d'authentification, le serveur ne
      // l'écrit jamais. L'envoyer ne servait à rien et, validé `@IsEmail()`
      // côté serveur, un email vide (profil créé par « Passer ») ou mal tapé
      // faisait échouer le PATCH ENTIER en 400 — le patch restait en attente
      // et `syncRemoteData` sautait à jamais le rapatriement du profil, donc
      // l'email du compte n'était jamais restauré.
      // Téléphone et WhatsApp ne sont PAS persistés localement (RGPD) : après
      // un redémarrage à froid ils valent '' jusqu'au premier GET du profil.
      // Les envoyer vides effaçait le numéro côté serveur.
      if (profile.phone.isNotEmpty) 'phone': profile.phone,
      if (profile.whatsApp.isNotEmpty) 'whatsApp': profile.whatsApp,
      'countryOfResidence': profile.countryOfResidence,
      'preferredLanguage': profile.preferredLanguage,
      'currentLevel': profile.currentLevel,
      'targetLevel': profile.targetLevel,
      'languageLevel': profile.languageLevel,
      'fieldIds': profile.fieldIds,
      'targetCountryIds': profile.targetCountryIds,
      // Deux champs, deux clés. Cette ligne valait
      // `profile.bacSeries ?? profile.gradeRange` : faute de colonne
      // `bacSeries` côté serveur, la série du bac voyageait DANS la moyenne
      // académique. Choisir « D » écrivait donc `gradeRange = 'D'`, et la
      // synchronisation suivante rapatriait « D » comme moyenne — la vraie
      // valeur était perdue sans que rien ne le signale. La colonne existe
      // depuis la migration 20260829140000_profile_bac_series.
      'gradeRange': profile.gradeRange,
      'bacSeries': profile.bacSeries,
      'annualTuitionBudgetEur': profile.annualTuitionBudgetEur,
      'preferredCurrency': profile.preferredCurrency,
      'wantsScholarshipSupport': profile.wantsScholarshipSupport,
      if (sends(ProfileConsentFields.newsletter))
        'scholarshipNewsletterOptIn': profile.wantsScholarshipNewsletter,
      // Seulement si le serveur l'a annoncé : un serveur antérieur refuserait
      // le PATCH entier (`forbidNonWhitelisted`).
      if (profile.promotionsEmailOptIn != null &&
          sends(ProfileConsentFields.promotionsEmail))
        'promotionsEmailOptIn': profile.promotionsEmailOptIn,
      // Même règle pour l'opt-in du push promotionnel (chantier juridique 57).
      if (profile.promotionsPushOptIn != null &&
          sends(ProfileConsentFields.promotionsPush))
        'promotionsPushOptIn': profile.promotionsPushOptIn,
      if (sends(ProfileConsentFields.notificationOptOuts))
        'disabledNotificationTypes': profile.disabledNotificationTypes,
      'availableDocuments': profile.availableDocuments,
      if (profile.monthlyBudgetEur != null)
        'monthlyBudgetEur': profile.monthlyBudgetEur,
      if (profile.aiConsentedAt != null &&
          sends(ProfileConsentFields.aiConsent))
        'aiConsentedAt': profile.aiConsentedAt!.toIso8601String(),
      if (profile.birthDate != null)
        'birthDate': profile.birthDate!.toIso8601String(),
      if (profile.guardianName != null) 'guardianName': profile.guardianName,
      if (profile.guardianContact != null)
        'guardianContact': profile.guardianContact,
      if (profile.guardianConsentedAt != null &&
          sends(ProfileConsentFields.guardianConsent))
        'guardianConsentedAt': profile.guardianConsentedAt!.toIso8601String(),
    };
  }
}
