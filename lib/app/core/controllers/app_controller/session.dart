part of '../app_controller.dart';

/// Ce que [_SessionMixin.finishAuthSession] a pu établir.
enum AuthSessionOutcome {
  /// Le compte est prêt : profil rapatrié (complet, vide ou absent côté
  /// serveur), ou déjà en cache. Le routage onboarding / accueil est sûr.
  ready,

  /// La session est ouverte, mais le profil n'a pas pu être LU (réseau,
  /// délai, serveur). On ne sait pas si l'élève a déjà un compte rempli :
  /// ni onboarding, ni écriture — seulement « Réessayer ».
  accountUnavailable,
}

/// Démarrage, session d’authentification, onboarding, déconnexion et suppression du compte.
mixin _SessionMixin on _AppControllerBase {
  Future<void> hydrate() async {
    final snapshot = await _repository.loadSnapshot();
    localeCode = snapshot.localeCode;
    hasSeenIntro = snapshot.hasSeenIntro;
    isGuestMode = snapshot.isGuestMode;
    isAppLockEnabled = snapshot.isAppLockEnabled;
    dataSaverEnabled = snapshot.dataSaverEnabled;
    analyticsConsentDecided = snapshot.analyticsConsentDecided;
    // ── Mesure d'audience : ACTIVE par défaut, refus explicite préservé ──────
    //
    // Revue du build 49 : l'analyse d'usage doit être active par défaut, et
    // les CGU l'annoncent (section « Mesure d'audience », `terms_analytics_body`,
    // et politique §9 `privacy_s9_body`).
    //
    // TOUT tient dans le ternaire, et c'est pour cela qu'il ne faut pas le
    // remplacer par un simple `snapshot.analyticsOptOut`. Deux populations
    // vivent dans ce champ et elles n'ont pas les mêmes droits :
    //
    //   • `decided == true` — l'utilisateur a TOUCHÉ l'interrupteur
    //     (Profil → « Analyse d'usage »). Son choix est rendu tel quel, y
    //     compris quand c'est un refus. Basculer le défaut ne doit JAMAIS
    //     retourner un refus explicite en acceptation : ce serait révoquer une
    //     décision prise, et sur ce terrain c'est exactement ce qu'un
    //     régulateur regarde.
    //
    //   • `decided == false` — l'utilisateur n'a jamais rien dit. C'est LA
    //     seule population que ce défaut concerne, et c'est elle qui passe de
    //     « éteint » à « allumé ».
    //
    // La valeur persistée d'un indécis est donc ignorée des deux côtés du
    // changement : avant elle était écrasée par `true`, elle l'est maintenant
    // par `false`. Rien à migrer, aucune écriture de rattrapage.
    analyticsOptOut =
        analyticsConsentDecided ? snapshot.analyticsOptOut : false;
    hasCompletedOnboarding = snapshot.hasCompletedOnboarding;
    onboardingSkipped = snapshot.onboardingSkipped;
    onboardingStep = snapshot.onboardingStep;
    profile = snapshot.profile;
    _savedItems
      ..clear()
      ..addAll(snapshot.savedItems);
    _savedItemTombstones
      ..clear()
      ..addAll(snapshot.savedItemTombstones);
    _cases
      ..clear()
      ..addAll(snapshot.cases);
    _orientationHistory
      ..clear()
      ..addAll(snapshot.orientationHistory);
    _searchHistory
      ..clear()
      ..addAll(snapshot.searchHistory);
    _purchasedCourseIds
      ..clear()
      ..addAll(snapshot.purchasedCourseIds);
    _reviewCredits = snapshot.reviewCredits;
    _reviewedCaseIds
      ..clear()
      ..addAll(snapshot.reviewedCaseIds);
    _completedRoadmapSteps = Map.from(snapshot.completedRoadmapSteps);
    _caseLastReadAt
      ..clear()
      ..addEntries(
        snapshot.caseLastReadAt.entries.map(
          (e) => MapEntry(
            e.key,
            DateTime.tryParse(e.value) ??
                DateTime.fromMillisecondsSinceEpoch(0),
          ),
        ),
      );
    themeMode = snapshot.themeMode;
    latestOrientationSession =
        _orientationHistory.isNotEmpty ? _orientationHistory.first : null;
    _pendingOrientationAnswers = Map.of(snapshot.pendingOrientationAnswers);
    pendingOrientationQuestionIndex = snapshot.pendingOrientationQuestionIndex;
    _profileNeedsPush = snapshot.profileNeedsPush;
    _pendingConsentKeys
      ..clear()
      ..addAll(
          snapshot.pendingConsentKeys.where(ProfileConsentFields.all.contains));
    _clampShippedLocale();
    if (snapshot.localeCode != localeCode ||
        snapshot.profile?.preferredLanguage != profile?.preferredLanguage) {
      _persist();
    }
    if (CatalogCacheService.isInitialized) {
      final cache = CatalogCacheService.instance;
      final raws = <String, String?>{
        for (final r in const [
          'fields',
          'countries',
          'institutions',
          'programs',
          'scholarships',
        ])
          r: cache.readRaw(r),
      };

      // Décodage JSON + fromJson d'environ un millier d'objets HORS du thread
      // principal : fait ici, il figeait l'interface au démarrage. Sur le web,
      // où les isolates n'existent pas, le décodage reste synchrone.
      final decoded = await decodeCachedCatalogInBackground(raws);
      fields
        ..clear()
        ..addAll(
            decoded.fields.isNotEmpty ? decoded.fields : MockCatalog.fields);
      countries
        ..clear()
        ..addAll(decoded.countries.isNotEmpty
            ? decoded.countries
            : MockCatalog.countries);
      institutions
        ..clear()
        ..addAll(decoded.institutions.isNotEmpty
            ? decoded.institutions
            : MockCatalog.institutions);
      programs
        ..clear()
        ..addAll(decoded.programs.isNotEmpty
            ? decoded.programs
            : MockCatalog.programs);
      scholarships
        ..clear()
        ..addAll(decoded.scholarships.isNotEmpty
            ? decoded.scholarships
            : MockCatalog.scholarships);
      // Aucune liste n'est retombée sur l'échantillon : ce sont les vraies
      // lignes du dernier chargement. Les appeler « données d'exemple » était
      // faux à chaque lancement d'un élève qui revient (audit build 57, n° 2).
      // « offline » est l'état exact (réelles, datées) ; son bandeau attend la
      // fin de la 1re synchro, voir `catalogFirstSyncSettled`.
      // Une liste vide dans l'échantillon (les bourses) n'y injecte rien.
      bool real(List<Object> fromCache, List<Object> sample) =>
          fromCache.isNotEmpty || sample.isEmpty;
      if (real(decoded.fields, MockCatalog.fields) &&
          real(decoded.countries, MockCatalog.countries) &&
          real(decoded.institutions, MockCatalog.institutions) &&
          real(decoded.programs, MockCatalog.programs) &&
          real(decoded.scholarships, MockCatalog.scholarships)) {
        _setCatalogDataState(CatalogDataState.offline);
      }
    } else {
      fields
        ..clear()
        ..addAll(MockCatalog.fields);
      countries
        ..clear()
        ..addAll(MockCatalog.countries);
      institutions
        ..clear()
        ..addAll(MockCatalog.institutions);
      programs
        ..clear()
        ..addAll(MockCatalog.programs);
      scholarships
        ..clear()
        ..addAll(MockCatalog.scholarships);
    }
    _applyMvpCountryLock();
    // Sans synchro distante, l'état du catalogue est déjà définitif.
    if (!AppConfig.enableRemoteSync) catalogFirstSyncSettled = true;
    if (AppConfig.enableRemoteSync) {
      // Local d'abord : la synchro part en arrière-plan au lieu de bloquer
      // `runApp` (environ 10 requêtes, 3 tentatives, 15 s de timeout — sur
      // un réseau 2G l'écran de démarrage restait affiché plusieurs minutes).
      // Le cache local s'affiche tout de suite ; la synchro met à jour
      // l'écran à la fin. Un compte connecté SANS profil local est géré par
      // `finishAuthSession`, qui attend cette synchro (voir `_inFlightSync`).
      unawaited(
        syncRemoteData(silent: true).catchError((Object e, StackTrace s) {
          safeRecordError(
            e,
            s,
            reason: 'hydrate.backgroundSync',
            domain: CrashlyticsObsDomain.sync,
            operation: 'hydrate_background_sync',
          );
        }),
      );
    }
    update();
  }

  void completeIntro() {
    hasSeenIntro = true;
    _repository.saveSnapshot(_snapshot);
    update();
  }

  void enterGuestMode() {
    // Revue avant la 58 : un compte CONNECTÉ ne devient jamais invité. Au
    // retour de Google, « Explorer sans compte » touché pendant la fin de
    // connexion laissait une session ouverte avec `isGuestMode` vrai ; le
    // mur suivant ouvrait un onboarding vide qui réécrivait le profil serveur.
    if (Get.isRegistered<AuthService>() && Get.find<AuthService>().isLoggedIn) {
      return;
    }
    isGuestMode = true;
    // L'invité commence sur l'Accueil, pas sur l'onglet que le compte
    // précédent avait laissé ouvert (souvent Profil, où sont « Se
    // déconnecter » et « Supprimer mon compte »).
    shellIndex = 0;
    hasCompletedOnboarding = true;
    profile = null;
    _profileNeedsPush = false;
    _pendingConsentKeys.clear();
    _persist();
    update();
  }

  /// Guest → sign-up conversion (KPB-156). Clears guest state so the boot
  /// router lands on the auth welcome screen, and resets onboarding so a
  /// converting visitor still personalizes their profile after signing in.
  /// [source] identifies the gate that triggered it (e.g. 'cases_gate',
  /// 'profile') for funnel attribution. No-op if not currently a guest.
  /// Callers navigate to AppBootScreen afterwards.
  void leaveGuestForSignup({String source = 'unknown'}) {
    if (!isGuestMode) return;
    AnalyticsService.instance.logGuestToSignup(source: source);
    isGuestMode = false;
    hasCompletedOnboarding = false;
    profile = null;
    _profileNeedsPush = false;
    _pendingConsentKeys.clear();
    _persist();
    update();
  }

  /// Termine une connexion (Google, code e-mail) ou un démarrage à froid
  /// avec session.
  ///
  /// N'attend QUE le compte : le profil, s'il n'est pas déjà en cache. Les
  /// dossiers, les favoris et le catalogue suivent en arrière-plan — avant la
  /// revue de la 58, l'écran du code restait en chargement pendant le
  /// téléchargement de toutes les formations (plus d'une minute en 3G).
  ///
  /// Une lecture du profil qui ÉCHOUE n'est jamais « pas de profil » : on
  /// rend [AuthSessionOutcome.accountUnavailable], sans toucher à
  /// `hasCompletedOnboarding` ni au profil. Avant, l'élève qui avait déjà un
  /// compte partait à l'onboarding et ses réponses écrasaient son profil
  /// serveur.
  Future<AuthSessionOutcome> finishAuthSession() async {
    isGuestMode = false;
    final generation = _sessionGeneration;
    var outcome = AuthSessionOutcome.ready;
    if (AppConfig.enableRemoteSync) {
      final hadProfile = profile != null;
      if (!hadProfile) outcome = await _pullAccountProfile();
      // Déconnexion pendant la lecture du profil : rien à terminer.
      if (_isStaleSession(generation)) return outcome;
      if (outcome == AuthSessionOutcome.ready) {
        // Le reste du compte (dossiers, favoris) et le catalogue, sans faire
        // attendre la navigation. Une synchro déjà en cours (celle de
        // l'invité, au démarrage) a pu partir SANS session : on la laisse
        // finir, puis on relance pour ce compte.
        //
        // Une déconnexion pendant cette attente (ou dans la fenêtre où la
        // session du compte parti est encore valide) annule la relance : sinon
        // elle partait APRÈS le reset, avec la génération du compte suivant et
        // un `_lastSyncAttemptAt` remis à zéro, relisait les dossiers de A
        // avec son jeton encore valide et les réécrivait sur disque.
        final running = _inFlightSync;
        unawaited(() async {
          if (isSyncing && running != null) await running;
          if (_isStaleSession(generation)) return;
          await syncRemoteData(silent: true, force: !hadProfile);
        }());
      }
    }
    accountLoadFailed = outcome == AuthSessionOutcome.accountUnavailable;
    if (accountLoadFailed) {
      update();
      return outcome;
    }
    maybeRestoreOnboardingFromProfile();
    unawaited(syncPushIdentity());
    // Tie the PostHog session (and any replay) to the backend user id — a UUID,
    // not PII. No-op when PostHog is not configured. Runs on login and on
    // cold-start-while-signed-in (both call this).
    final userId = profile?.id;
    if (userId != null) {
      unawaited(AnalyticsService.instance.identifyUser(userId));
    }
    _persist();
    update();
    return outcome;
  }

  /// Lit le profil du compte qui vient de se connecter.
  ///
  /// Le serveur répond toujours, même pour un nouveau compte (profil vide,
  /// que [maybeRestoreOnboardingFromProfile] laisse partir à l'onboarding).
  /// Un 404 est lu de la même façon : « pas de profil », donc onboarding.
  /// Toute autre erreur — réseau, délai, 5xx, 401 — est une lecture ratée.
  Future<AuthSessionOutcome> _pullAccountProfile() async {
    final generation = _sessionGeneration;
    try {
      final profileJson = await retryTransient(_apiClient.getProfile);
      // Profil du compte qui vient de se déconnecter : jamais réécrit.
      if (_isStaleSession(generation)) return AuthSessionOutcome.ready;
      profile = _withPendingConsents(ProfileApiCodec.userProfileFromApi(
        profileJson,
        fallbackLocale: localeCode,
      ));
      localeCode = profile?.preferredLanguage ?? localeCode;
      _clampShippedLocale();
      return AuthSessionOutcome.ready;
    } catch (error, stack) {
      if (_isStaleSession(generation)) return AuthSessionOutcome.ready;
      if (error is DioException && error.response?.statusCode == 404) {
        return AuthSessionOutcome.ready;
      }
      syncError = userFacingSyncError(error, localeCode);
      safeRecordError(
        error,
        stack,
        reason: 'finishAuthSession.profile',
        domain: CrashlyticsObsDomain.sync,
        operation: 'finish_auth_session_profile',
      );
      return AuthSessionOutcome.accountUnavailable;
    }
  }

  void maybeRestoreOnboardingFromProfile() {
    final current = profile;
    if (current == null || hasCompletedOnboarding) return;
    if (current.completionScore >= 0.5 ||
        ((current.currentLevel ?? '').trim().isNotEmpty &&
            current.fieldIds.isNotEmpty)) {
      hasCompletedOnboarding = true;
    }
  }

  void saveOnboardingProgress(int step, UserProfile partialProfile) {
    onboardingStep = step;
    profile = _fromOnboarding(partialProfile);
    _profileNeedsPush = true;
    _persist();
    unawaited(_pushProfileUpdate());
  }

  /// « Passer » l'onboarding.
  ///
  /// [ageDeclaration] (onboarding V2, où « Passer » existe dès la page 1) :
  /// la date de naissance et, pour un mineur, l'accord du représentant légal
  /// que l'élève a DÉJÀ saisis avant de passer. Ils entrent dans le profil
  /// local, marqué « à pousser », AVANT toute synchro : sans ça, un mineur qui
  /// passait en page 1 perdait sa date de naissance, et le profil vide poussé
  /// puis rapatrié n'avait plus d'âge — ni la porte de l'IA ni l'étape tuteur
  /// de « Mes 10 bourses » ne savaient plus qu'il était mineur.
  /// Absent (ancien parcours) : comportement inchangé.
  void skipOnboarding({OnboardingAgeDeclaration? ageDeclaration}) {
    onboardingSkipped = true;
    onboardingStep = 0;
    hasCompletedOnboarding = true;
    isGuestMode = false;
    profile ??= UserProfile(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      accountType: AccountType.student,
      fullName: '',
      email: _sessionEmail ?? '',
      phone: '',
      whatsApp: '',
      countryOfResidence: '',
      preferredLanguage: localeCode,
    );
    final birthDate = ageDeclaration?.birthDate;
    if (ageDeclaration != null && birthDate != null) {
      final current = profile!;
      final withAge = current.copyWith(birthDate: birthDate);
      final next = withAge.isMinor && ageDeclaration.guardianConsented
          ? withAge.copyWith(
              guardianName: ageDeclaration.guardianName,
              guardianContact: ageDeclaration.guardianContact,
              guardianConsentedAt:
                  current.guardianConsentedAt ?? DateTime.now(),
            )
          : withAge;
      _pendingConsentKeys.addAll(ProfileConsentFields.changed(current, next));
      profile = next;
      _profileNeedsPush = true;
    }
    _persist();
    update();
    if (birthDate != null) unawaited(_pushProfileUpdate());
    Get.offAllNamed(AppRoutes.home);
  }

  /// Le profil que l'onboarding vient de reconstruire, prêt à remplacer le
  /// profil local (F24).
  ///
  /// L'onboarding ne montre que la lettre d'information et l'accord du
  /// représentant légal : seuls eux peuvent devenir des consentements « en
  /// attente ». Les autres (offres KPB, coupures de notifications, accord IA)
  /// sont absents du profil qu'il reconstruit de zéro ; on garde ceux qu'on
  /// connaissait au lieu de les remplacer par « rien », qui serait ensuite
  /// affiché — et, avant ce correctif, renvoyé au serveur.
  UserProfile _fromOnboarding(UserProfile built) {
    final previous = profile;
    final next = ProfileConsentFields.carryOver(
      built,
      previous,
      ProfileConsentFields.all.difference(ProfileConsentFields.onboardingOwned),
    );
    _pendingConsentKeys.addAll(ProfileConsentFields.changed(
      previous,
      next,
      keys: ProfileConsentFields.onboardingOwned,
    ));
    return next;
  }

  /// Email du compte connecté (Supabase), ou `null` hors session.
  String? get _sessionEmail => Get.isRegistered<AuthService>()
      ? Get.find<AuthService>().sessionEmail
      : null;

  bool get needsProfileCompletionBanner =>
      onboardingSkipped || (profile?.completionScore ?? 0) < 0.5;

  void completeOnboarding(UserProfile newProfile) {
    unawaited(completeOnboardingSynced(newProfile));
  }

  /// Same as [completeOnboarding], but the returned future resolves once the
  /// profile PATCH has been attempted. The AHA moment (P0-D) awaits this so
  /// `GET /matches/aha-moment` scores the profile the user just submitted
  /// instead of a stale/empty server copy. Push failures still resolve (the
  /// screen falls back to local scoring); `_profileNeedsPush` keeps the retry.
  Future<void> completeOnboardingSynced(UserProfile newProfile) async {
    profile = _fromOnboarding(newProfile);
    localeCode = newProfile.preferredLanguage;
    // Apply the language chosen during onboarding to all `.tr` strings.
    _applyLocaleToUi();
    hasCompletedOnboarding = true;
    onboardingSkipped = false;
    onboardingStep = 0;
    isGuestMode = false;
    // Note: don't clear _cases here. Onboarding sets the profile; it doesn't
    // imply the user has no cases (e.g. they could be completing a missing
    // profile to unblock submitCase, which would discard the case they just
    // built). The next syncRemoteData will reconcile from the server.
    _profileNeedsPush = true;
    _persist();
    update();
    unawaited(syncPushIdentity());
    if (AppConfig.enableRemoteSync) {
      unawaited(syncRemoteData(silent: true));
    }
    await _pushProfileUpdate();
  }

  /// Temps accordé au retrait du jeton push côté serveur avant d'effacer la
  /// session (F25) : au-delà, la déconnexion continue sans lui.
  static const Duration _pushDetachBudget = Duration(seconds: 3);

  Future<void> logout() async {
    unawaited(AnalyticsService.instance.logLogout());
    // Retrait du jeton push côté serveur AVANT d'effacer la session (audit 57,
    // F25). Lancé en dernier, le DELETE partait après `signOut` (Dio pose
    // l'en-tête dans une tâche ultérieure) : sans jeton d'accès, 401, et
    // l'appareil restait rattaché au compte. Au mieux : borné, et sans
    // attente hors ligne — la déconnexion ne bloque jamais.
    final pushDetached = PushService.instance.logout();
    // Fenêtre de déconnexion (audit du 22/11/2026, n° 3) : de la remise à
    // zéro jusqu'à l'effacement de la session, le jeton du compte parti reste
    // valide. Aucune synchro ne démarre et aucun écrivain n'écrit pendant ce
    // créneau (voir `_isStaleSession`) ; à sa fermeture, la génération change
    // encore, pour que ce qui a démarré dedans reste périmé.
    _sessionClosings++;
    try {
      // Keep the historical logout contract: callers that do not await this
      // Future must still observe an anonymous in-memory state immediately.
      // Session/cache cleanup remains awaited below before the Future
      // completes.
      _resetUserState();
      // Effacer AVANT de réécrire l'état anonyme : `clear` emporte aussi la
      // copie d'un instantané illisible (profil, dossiers en clair) que la
      // simple réécriture laissait au compte suivant (audit du 22/11/2026,
      // n° 34). Les deux écritures partent dans cet ordre, sans attente :
      // l'état anonyme reste observable immédiatement.
      unawaited(_repository.clear());
      _persist();
      update();
      if (ConnectivityService.instance.isOnline) {
        try {
          await pushDetached.timeout(_pushDetachBudget);
        } catch (_) {
          // Délai dépassé : le jeton invalidé chez FCM fera répondre
          // `UNREGISTERED` au prochain envoi, et le serveur le supprimera.
        }
      }
      if (Get.isRegistered<AuthService>()) {
        await Get.find<AuthService>().clearSession();
      }
      // Les messages en attente appartiennent au compte qui se déconnecte :
      // sans ce vidage, ils étaient rejoués sous le compte suivant (téléphone
      // partagé).
      try {
        await CaseMessageOutbox.instance.clear();
      } catch (_) {
        // Outbox not initialized in this session — nothing to clear.
      }
      await _clearSuccessLabLocalData();
    } finally {
      _closeSessionWindow();
    }
  }

  /// La déconnexion demandée depuis un écran : l'écran de démarrage s'ouvre tout
  /// de suite et montre l'attente, puis l'écran d'entrée.
  ///
  /// Attendre la fin de [logout] avant de changer d'écran laissait voir
  /// l'accueil d'un compte déjà vidé : « Salut 👋 », « Devenir partenaire ».
  Future<void> logoutToBootScreen() {
    final done = logout();
    unawaited(Get.offAll(() => const AppBootScreen()));
    return done;
  }

  /// Ferme la fenêtre de déconnexion ouverte par `logout` / `deleteAccount`.
  void _closeSessionWindow() {
    _sessionGeneration++;
    _sessionClosings--;
    // L'écran de démarrage attendait la fin (voir `isSigningOut`).
    update();
  }

  bool _sessionLossInProgress = false;

  /// The Supabase session is gone for good (revoked refresh token, signed out
  /// by the SDK). Single entry point for the API client's permanent-failure
  /// path, the `signedOut` auth listener and the cold-start check, so the
  /// user is logged out and routed to the auth screen exactly once — instead
  /// of staying in the shell with no session while local edits silently stop
  /// syncing.
  Future<void> handleSessionLost() async {
    if (_sessionLossInProgress || profile == null || isGuestMode) return;
    _sessionLossInProgress = true;
    try {
      await logoutToBootScreen();
      KpbToast.error(
        'api_client_session_expired_message'.tr,
        title: 'api_client_session_expired_title'.tr,
      );
    } finally {
      _sessionLossInProgress = false;
    }
  }

  /// Everything that belongs to the signed-in user, in ONE place. Logout and
  /// account deletion each kept their own partial list: credits, purchases,
  /// roadmap steps, read markers and remote ids survived a logout and were
  /// re-persisted for the next account on a shared phone.
  void _resetUserState() {
    // Les réponses encore en vol appartiennent au compte qui part : elles
    // seront abandonnées (voir `_sessionGeneration`). La synchro en cours ne
    // bloque plus celle du compte suivant, et la relance différée de la file
    // des messages ne part plus sous ce compte-là.
    _sessionGeneration++;
    // Le socket temps réel quitte la room du compte parti. Les jetons des
    // écrans restent : la prochaine ouverture de dossier reconnecte.
    unawaited(_caseSocket.disconnect());
    _caseSocketGeneration = null;
    _caseTypingToken++;
    isCaseAdvisorTyping = false;
    isSyncing = false;
    _inFlightSync = null;
    _cancelOutboxRetry();
    profile = null;
    accountLoadFailed = false;
    // Le compte suivant (ou l'invité) repart de l'Accueil.
    shellIndex = 0;
    _profileNeedsPush = false;
    _pendingConsentKeys.clear();
    hasCompletedOnboarding = false;
    isGuestMode = false;
    latestOrientationSession = null;
    _savedItems.clear();
    _savedItemTombstones.clear();
    _remoteSavedItemIds.clear();
    _cases.clear();
    _caseLastReadAt.clear();
    _orientationHistory.clear();
    _searchHistory.clear();
    _pendingOrientationAnswers = {};
    pendingOrientationQuestionIndex = 0;
    _purchasedCourseIds.clear();
    _reviewCredits = 0;
    _reviewedCaseIds.clear();
    _completedRoadmapSteps = {};
    _commercialLeads.clear();
    // Statistiques du conseiller : elles appartiennent aussi au compte.
    commercialStats = CommercialStats.empty;
    commercialLeadsError = null;
    // Chargements du conseiller parti : sans ça, le dédoublonnage ignorait le
    // chargement du conseiller suivant tant que celui du premier était en vol.
    isLoadingCommercialLeads = false;
    isLoadingCommercialStats = false;
    _lastSyncAttemptAt = null;
    _syncBackoffUntil = null;
    _resetScholarshipFollowState();
    // Communauté : fiche membre, blocages de la session et cache disque
    // appartiennent au compte.
    CommunityStore.instance.reset();
  }

  /// GDPR / store-required account deletion (KPB-67). When remote sync is on we
  /// require the server delete to succeed first — a local-only wipe would
  /// orphan the backend + Supabase records — so a failure throws and nothing is
  /// erased, letting the UI ask the user to retry online. On success we erase
  /// every local store (snapshot, offline outbox, catalog cache), drop the push
  /// identity + session, and reset in-memory state.
  Future<void> deleteAccount() async {
    if (AppConfig.enableRemoteSync) {
      await _apiClient.deleteAccount();
    }
    // Même fenêtre que `logout` : le compte est supprimé côté serveur, plus
    // rien de lui n'est réécrit ni sur disque ni en mémoire pendant le
    // nettoyage. Ouverte APRÈS la suppression : si elle échoue, le compte
    // reste ouvert et ses requêtes en vol ne sont pas perdues.
    _sessionClosings++;
    try {
      // L'identité PostHog du compte supprimé ne doit pas survivre (RGPD) :
      // sans cette remise à zéro, la session suivante sur ce téléphone était
      // attribuée à son distinct_id.
      unawaited(AnalyticsService.instance.resetIdentity());
      unawaited(PushService.instance.logout());
      if (Get.isRegistered<AuthService>()) {
        await Get.find<AuthService>().clearSession();
      }
      await _wipeLocalData();
      _resetUserState();
      update();
    } finally {
      _closeSessionWindow();
    }
  }

  Future<void> _wipeLocalData() async {
    await _repository.clear();
    try {
      await CaseMessageOutbox.instance.clear();
    } catch (_) {
      // Outbox not initialized in this session — nothing to clear.
    }
    if (CatalogCacheService.isInitialized) {
      await CatalogCacheService.instance.clear();
    }
    await _clearSuccessLabLocalData();
  }

  Future<void> _clearSuccessLabLocalData() async {
    // `main.dart` initializes Hive through the catalog service before creating
    // the controller. Lightweight unit tests intentionally skip that boot
    // sequence, so they must not try to open disk-backed boxes without a path.
    if (!CatalogCacheService.isInitialized) return;
    try {
      await SuccessLabCacheService.clearAll();
    } catch (_) {
      // Hive may not have been initialized in this session.
    }
    try {
      await SuccessLabOutbox.clearAll();
    } catch (_) {
      // Hive may not have been initialized in this session.
    }
  }

  /// GDPR data export (portability). Prefers the backend's authoritative
  /// aggregate of all user-owned records; falls back to the local profile when
  /// remote sync is off.
  Future<Map<String, dynamic>> exportData() async {
    if (AppConfig.enableRemoteSync) {
      return _apiClient.getAccountExport();
    }
    final current = profile;
    return <String, dynamic>{
      'exportedAt': DateTime.now().toIso8601String(),
      'profile': current == null
          ? null
          : _userProfilePayload(current, allConsents: true),
    };
  }

  /// Rattache le jeton push de cet appareil au compte connecté. Seul
  /// l'identifiant part, vers notre backend : le ciblage (niveau, pays visé)
  /// se calcule côté serveur à partir du profil qu'il détient déjà. Sans effet
  /// tant que le push n'est pas initialisé.
  @override
  Future<void> syncPushIdentity() async {
    final current = profile;
    if (current == null) return;
    await PushService.instance.login(userId: current.id);
  }
}
