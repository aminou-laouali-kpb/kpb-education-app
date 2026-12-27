import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart'
    show compute, kIsWeb, visibleForTesting;
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../navigation/shell_tabs.dart';
import '../services/analytics_service.dart';
import '../navigation/app_boot_screen.dart';
import '../ui/app_tokens.dart';
import '../ui/kpb_haptics.dart';
import '../services/case_message_outbox.dart';
import '../services/case_socket_service.dart';
import '../services/safe_crashlytics.dart';
import '../services/connectivity_service.dart';

import '../observability/crashlytics_observability.dart';
import '../config/app_config.dart';
import '../config/app_routes.dart';
import '../data/mock_catalog.dart';
import '../data/notification_opt_out.dart';
import '../data/profile_consent_fields.dart';
import '../data/orientation_engine.dart';
import '../data/orientation_questions_m4.dart';
import '../data/roadmap_engine.dart';
import '../models/app_models.dart';
import '../models/scholarship_match.dart';
import '../repositories/app_api_client.dart';
import '../repositories/app_repository.dart';
import '../repositories/app_snapshot.dart';
import '../utils/country_utils.dart';
import '../utils/user_facing_sync_error.dart';
import '../utils/search_text.dart';
import '../data/case_api_codec.dart';
import '../data/profile_api_codec.dart';
import '../i18n/app_locale.dart';
import '../translations/app_translations.dart';
import '../data/saved_item_api_codec.dart';
import '../services/app_search_service.dart';
import '../data/content_api_codec.dart';
import '../services/catalog_remote_sync.dart';
import '../services/catalog_cache_service.dart';
import '../services/community_store.dart';
import '../services/push_service.dart';
import '../services/followed_scholarships_store.dart';
import '../services/scholarship_match_store.dart';
import '../services/scholarships_offline_cache.dart';
import '../services/remote_feature_flags.dart';
import '../services/sync_conflict_merge.dart';
import '../services/sync_telemetry.dart';
import '../services/transient_retry.dart';
import '../services/auth_service.dart';
import '../services/success_lab_cache_service.dart';
import '../services/success_lab_outbox.dart';
import '../ui/components/kpb_toast.dart';

part 'app_controller/search.dart';
part 'app_controller/roadmap.dart';
part 'app_controller/commercial.dart';
part 'app_controller/parcours.dart';
part 'app_controller/referral_credits.dart';
part 'app_controller/session.dart';
part 'app_controller/preferences.dart';
part 'app_controller/saved_items.dart';
part 'app_controller/scholarship_follow.dart';
part 'app_controller/orientation.dart';
part 'app_controller/cases.dart';
part 'app_controller/catalog_sync.dart';

/// What the catalog on screen actually **is** right now.
///
/// The client used to know a single boolean (`catalogIsSampleData`), which
/// collapsed two very different situations into one alarming message. The sync
/// layer already distinguishes them ([CatalogSyncOutcome]); this is the
/// consumer side of that contract:
///
///  * [live] — real rows from the backend. No banner. An authoritative *empty*
///    catalog also lands here: "the server has zero rows" is a fact about the
///    data, not a degradation, and the lists were emptied to match it.
///  * [sample] — the bundled `MockCatalog` seed is on screen: plausible but
///    **fake** rows (never synced, or the service is unavailable and no real
///    snapshot exists). Loud banner — the product promises verifiable data.
///  * [offline] — the service is unavailable but the last **real** snapshot was
///    replayed from Hive. The rows are true, merely dated, so the banner is
///    discreet and says so instead of crying "sample data".
enum CatalogDataState { live, sample, offline }

/// How bad each state is, for the aggregation rule below. Not exposed: callers
/// should compare through [aggregateCatalogDataState], not by ordering.
int _catalogStateSeverity(CatalogDataState state) => switch (state) {
      CatalogDataState.live => 0,
      CatalogDataState.offline => 1,
      CatalogDataState.sample => 2,
    };

/// Folds the per-resource [CatalogSyncOutcome]s of one sync into the single
/// state the shell shows.
///
/// **Aggregation rule: the worst situation wins — `sample` > `offline` > `live`.**
/// Resources are synced independently, so they can disagree (countries served
/// live while scholarships fell back to yesterday's snapshot). The banner must
/// describe the weakest data the user can reach, otherwise a "live" claim would
/// cover dated rows one tap away. An empty [outcomes] means nothing was
/// resolved at all, which is exactly the bundled-seed situation → [sample].
///
/// Only the five `/catalog/*` resources feed this. Editorial `/content/*`
/// resources are deliberately excluded: their endpoint has no `source`
/// envelope and no 503 contract yet, so an empty response there is a no-op
/// that keeps the bundled seed — feeding that into the fold would pin the app
/// to a permanent "sample data" banner because a content table is unpopulated.
CatalogDataState aggregateCatalogDataState(
  Iterable<CatalogSyncOutcome> outcomes,
) {
  var worst = CatalogDataState.live;
  var sawAny = false;
  for (final outcome in outcomes) {
    sawAny = true;
    final state = switch (outcome) {
      CatalogSyncOutcome.live => CatalogDataState.live,
      CatalogSyncOutcome.empty => CatalogDataState.live,
      CatalogSyncOutcome.offlineCache => CatalogDataState.offline,
    };
    if (_catalogStateSeverity(state) > _catalogStateSeverity(worst)) {
      worst = state;
    }
  }
  return sawAny ? worst : CatalogDataState.sample;
}

class AppController extends _AppControllerBase
    with
        _SearchMixin,
        _RoadmapMixin,
        _CommercialMixin,
        _ParcoursMixin,
        _ReferralCreditsMixin,
        _SessionMixin,
        _PreferencesMixin,
        _SavedItemsMixin,
        _ScholarshipFollowMixin,
        _OrientationMixin,
        _CasesMixin,
        _CatalogSyncMixin {
  AppController({
    required super.repository,
    super.apiClient,
    super.caseSocket,
  }) {
    // Le « Mode données réduites » coupe aussi les animations
    // (KpbMotion.of) : les tokens lisent ce réglage par cette sonde.
    KpbMotion.dataSaverProbe = () => dataSaverEnabled;
  }

  static const int shellTabCount = StudentShellTab.count;

  /// Every state change goes through `update()`: drop the memoized search
  /// scorer so the next read sees the new catalogue / profile.
  @override
  void update([List<Object>? ids, bool condition = true]) {
    _invalidateSearchCache();
    super.update(ids, condition);
  }

  /// Mutations persist before (or without) notifying: invalidate there too,
  /// so a read between a mutation and its `update()` is never stale.
  @override
  void _persist() {
    _invalidateSearchCache();
    super._persist();
  }
}

abstract class _AppControllerBase extends GetxController {
  static const int shellTabCount = StudentShellTab.count;

  _AppControllerBase({
    required AppRepository repository,
    AppApiClient? apiClient,
    CaseSocketService? caseSocket,
  })  : _repository = repository,
        _apiClient = apiClient ?? AppApiClient(),
        _caseSocket = caseSocket ?? CaseSocketService();

  final AppRepository _repository;
  final AppApiClient _apiClient;

  // ── Implemented by the mixins, used across them ─────────────────────────
  void _applyLocaleToUi();
  void _applyMvpCountryLock();
  void _clampShippedLocale();
  Future<void> _createRemoteCase(StudentCase localCase);
  StudentCase _carryUndeliveredBubbles(
      StudentCase incoming, StudentCase? previous);
  Future<void> _createRemoteSavedItem(SavedItem item);
  Future<void> _deleteRemoteSavedItem(SavedItem item);
  Future<void> _pushProfileUpdate();

  /// Le PATCH de profil en cours, que la synchro rejoint au lieu d'en lancer
  /// un second en parallèle (fin d'onboarding : deux PATCH simultanés).
  Future<void>? _profilePushInFlight;
  String _savedItemKey(SavedItemType type, String itemId);
  Map<String, dynamic> _userProfilePayload(UserProfile profile,
      {bool allConsents = false});
  UserProfile _withPendingConsents(UserProfile fromServer);
  Future<void> flushPendingCaseMessages();
  bool isSaved(SavedItemType type, String itemId);
  Future<void> ensureSaved(SavedItemType type, String itemId);
  Future<void> ensureUnsaved(SavedItemType type, String itemId);
  void _resetScholarshipFollowState();
  void _cancelOutboxRetry();
  Future<void> syncPushIdentity();
  Future<void> syncRemoteData({bool silent = false, bool force = false});
  void _setCatalogDataState(CatalogDataState state);

  /// Expose the API client for feature screens that need direct calls.
  AppApiClient get apiClient => _apiClient;

  String localeCode = 'fr';
  bool hasSeenIntro = false;
  bool isGuestMode = false;
  bool isAppLockEnabled = false;

  /// Data-saver mode — when on, the UI skips non-essential network images.
  bool dataSaverEnabled = false;

  /// Product analytics, Crashlytics, and session replay remain off until the
  /// user makes an explicit choice in the profile privacy setting.
  bool analyticsOptOut = true;
  bool analyticsConsentDecided = false;
  bool hasCompletedOnboarding = false;
  bool onboardingSkipped = false;
  int onboardingStep = 0;
  ThemeMode themeMode = ThemeMode.system;
  int shellIndex = 0;
  int commercialShellIndex = 0;
  int selectedOrientationQuestion = 0;
  bool isSyncing = false;

  /// The sync currently running, so [finishAuthSession] can wait for it
  /// instead of being silently skipped by the `isSyncing` guard.
  Future<void>? _inFlightSync;

  /// Génération de la session utilisateur (audit du 22/11/2026, n° 3).
  ///
  /// Incrémentée à chaque changement de compte ([_resetUserState] : logout,
  /// session perdue, suppression du compte). Chaque écrivain asynchrone
  /// (synchro, création distante d'un dossier ou d'un favori, vidage de la
  /// file des messages…) la capture AVANT son premier `await` et la compare
  /// après chaque `await` : si elle a changé, la réponse appartient au compte
  /// qui est parti et elle est abandonnée sans bruit. Avant, une réponse
  /// arrivée après la déconnexion remettait en mémoire les dossiers et les
  /// favoris du compte A, les écrivait sur disque, puis la synchro les
  /// fusionnait dans le compte B (téléphone partagé).
  int _sessionGeneration = 0;

  /// Vrai si [generation] (capturée au début d'une tâche asynchrone) n'est
  /// plus celle du compte courant : la tâche ne doit plus toucher à l'état.
  ///
  /// Vrai aussi PENDANT une déconnexion (ou une suppression du compte) : entre
  /// la remise à zéro et l'effacement de la session Supabase (retrait du jeton
  /// push, jusqu'à 3 s), le jeton du compte parti reste valide. Une tâche
  /// lancée dans cette fenêtre capturerait la génération d'après le reset et
  /// relirait les données de ce compte : elle n'écrit rien, et la génération
  /// est de nouveau incrémentée à la fin de la déconnexion pour qu'elle reste
  /// périmée ensuite.
  bool _isStaleSession(int generation) =>
      generation != _sessionGeneration || _isSessionClosing;

  /// Déconnexions (ou suppressions du compte) en cours. Un compteur et non un
  /// booléen : `handleSessionLost` peut relancer `logout` pendant qu'un autre
  /// tourne encore, et le premier à finir ne doit pas rouvrir la fenêtre.
  int _sessionClosings = 0;

  /// Vrai entre la remise à zéro de l'état et l'effacement de la session :
  /// aucune synchro ni écriture d'état du compte ne démarre dans ce créneau.
  bool get _isSessionClosing => _sessionClosings > 0;

  /// Une déconnexion est en cours : l'état est déjà vide, la session encore
  /// ouverte. L'écran de démarrage attend au lieu de router.
  bool get isSigningOut => _isSessionClosing;

  /// Session ouverte mais profil illisible au dernier `finishAuthSession`
  /// (réseau, serveur). L'écran de démarrage propose alors « Réessayer »
  /// au lieu de l'onboarding. En mémoire seulement.
  bool accountLoadFailed = false;
  DateTime? lastSyncedAt;
  String? syncError;

  /// What the catalog on screen actually is — see [CatalogDataState].
  ///
  /// Starts at [CatalogDataState.sample] because that is the truth before the
  /// first sync: the lists below are seeded from `MockCatalog`. Recomputed at
  /// the end of every catalog sync from the per-resource outcomes, so a later
  /// successful sync returns to [CatalogDataState.live] and the banner
  /// disappears without an app restart (the shell rebuilds on `update()`).
  CatalogDataState catalogDataState = CatalogDataState.sample;

  /// Historical boolean, now derived. Kept because "are we on fake rows?" is a
  /// genuinely different question from "is anything off?", and callers that
  /// only care about the fake-data case should not have to know the enum.
  bool get catalogIsSampleData => catalogDataState == CatalogDataState.sample;

  /// When the replayed snapshot was written, for the `offline` banner's
  /// freshness label. Non-null only while [catalogDataState] is
  /// [CatalogDataState.offline]. Read once per sync from the Hive cache's
  /// existing `lastSyncedAt` so the banner never touches Hive during a build.
  DateTime? catalogSnapshotAt;

  /// True once any sync put real rows (live or replayed snapshot) in the lists.
  /// Guards the failure path: a sync that dies before reaching the catalog must
  /// not relabel already-loaded real data as "sample".
  bool _catalogEverLoadedRealRows = false;

  /// Vrai dès que la 1re synchro du catalogue de la session est terminée,
  /// réussie ou non. Avant, aucun bandeau de catalogue : « connexion au
  /// serveur impossible » s'affichait pendant que la synchro avançait, alors
  /// que le serveur répondait (audit build 57, n° 2).
  bool catalogFirstSyncSettled = false;
  UserProfile? profile;
  OrientationSession? latestOrientationSession;

  // Catalog data always initialized from MockCatalog (static content).
  // Operational data (cases, profile, savedItems) is synced from remote.
  final List<FieldModel> fields = <FieldModel>[];
  final List<CountryModel> countries = <CountryModel>[];
  final List<InstitutionModel> institutions = <InstitutionModel>[];
  final List<ProgramModel> programs = <ProgramModel>[];
  final List<ScholarshipModel> scholarships = <ScholarshipModel>[];
  final List<ServiceOffer> serviceOffers =
      List<ServiceOffer>.of(MockCatalog.serviceOffers);
  final List<SupportDestination> supportDestinations =
      List<SupportDestination>.of(MockCatalog.supportDestinations);
  final List<ArticleModel> articles =
      List<ArticleModel>.of(MockCatalog.articles);
  final List<ForumCategoryModel> forumCategories =
      List<ForumCategoryModel>.of(MockCatalog.forumCategories);
  final List<ForumTopicTagModel> forumTopicTags =
      List<ForumTopicTagModel>.of(MockCatalog.forumTopicTags);
  final List<OrientationQuestion> orientationQuestions = [
    ...MockCatalog.orientationQuestions,
    ...orientationQuestionsM4Extension,
  ];

  final List<SavedItem> _savedItems = <SavedItem>[];
  // Keys of saved items deleted locally but not yet confirmed by the server.
  final Set<String> _savedItemTombstones = <String>{};
  final List<StudentCase> _cases = <StudentCase>[];
  final Map<String, CountryModel> _countryDetailCache =
      <String, CountryModel>{};
  final CaseSocketService _caseSocket;

  /// Écrans de dossier abonnés au temps réel, du plus ancien au plus récent :
  /// le socket suit le dernier (voir `connectCaseDetailSocket`).
  final List<_CaseSocketLease> _caseSocketLeases = <_CaseSocketLease>[];

  /// Change à chaque alignement du socket sur la pile ; un alignement dépassé
  /// s'arrête après son attente.
  int _caseSocketRevision = 0;

  /// Génération de session sous laquelle le socket a rejoint son dossier.
  int? _caseSocketGeneration;

  /// Change à chaque signal « en train d'écrire » et à chaque changement de
  /// dossier : la minuterie d'effacement d'un signal dépassé ne fait rien.
  int _caseTypingToken = 0;
  final Map<String, DateTime> _caseLastReadAt = <String, DateTime>{};
  // True while the remote participant is typing (shown in CaseDetailScreen).
  bool isCaseAdvisorTyping = false;
  final List<OrientationSession> _orientationHistory = <OrientationSession>[];
  final Map<String, String> _remoteSavedItemIds = <String, String>{};

  /// True after local profile edits until PATCH `/profiles/me` succeeds (offline sync conflict avoidance).
  bool _profileNeedsPush = false;

  /// Consentements changés ICI et pas encore accusés par le serveur (F24) :
  /// les seuls que le PATCH du profil transporte. Voir [ProfileConsentFields].
  final Set<String> _pendingConsentKeys = <String>{};
  DateTime? _lastSyncAttemptAt;
  DateTime? _syncBackoffUntil;
  static const Duration _minSyncInterval = Duration(seconds: 30);
  final List<String> _searchHistory = <String>[];
  Map<String, List<String>> _pendingOrientationAnswers = {};
  final List<String> _purchasedCourseIds = <String>[];
  // No-cash referral reward balance (KPB-77). Backend is the source of truth;
  // this is the last-synced value, persisted for cold-start display.
  int _reviewCredits = 0;
  // Cases the student has already been prompted to review at admission (KPB-75).
  final List<String> _reviewedCaseIds = <String>[];
  Map<String, List<String>> _completedRoadmapSteps = {};
  int pendingOrientationQuestionIndex = 0;
  bool isSubmittingOrientation = false;
  String? universitiesInitialFieldId;
  final List<CommercialLead> _commercialLeads = <CommercialLead>[];
  bool isLoadingCommercialLeads = false;
  String? commercialLeadsError;
  CommercialStats commercialStats = CommercialStats.empty;
  bool isLoadingCommercialStats = false;

  // ── Parcours & Témoignages (Chantier C) ───────────────────────────────────
  final List<ParcoursStory> _parcoursStories = <ParcoursStory>[];
  bool isLoadingParcours = false;

  /// Le serveur a-t-il déjà été interrogé pour les parcours pendant cette
  /// session (succès ou échec) ? Voir `fetchParcoursStories`.
  bool _parcoursRefreshAttempted = false;
  String? parcoursError;
  // Discovery state (theme + search) — see _ParcoursMixin.
  String? parcoursFieldFilter; // null = "All"
  String parcoursQuery = '';

  List<SavedItem> get savedItems => List.unmodifiable(_savedItems);
  List<StudentCase> get cases => List.unmodifiable(_cases);
  List<OrientationSession> get orientationHistory =>
      List.unmodifiable(_orientationHistory);
  List<String> get searchHistory => List.unmodifiable(_searchHistory);
  List<String> get purchasedCourseIds => List.unmodifiable(_purchasedCourseIds);
  int get reviewCredits => _reviewCredits;

  /// Whether the admission-milestone review prompt has already been shown for
  /// this case (KPB-75) — so we ask at most once.
  bool hasReviewedCase(String caseId) => _reviewedCaseIds.contains(caseId);

  /// Mark a case's review prompt as handled (submitted or dismissed) + persist.
  void markCaseReviewed(String caseId) {
    if (_reviewedCaseIds.contains(caseId)) return;
    _reviewedCaseIds.add(caseId);
    _persist();
  }

  Map<String, List<String>> get pendingOrientationAnswers =>
      Map.unmodifiable(_pendingOrientationAnswers);

  bool get isStudent => profile?.accountType == AccountType.student;
  bool get isParent => profile?.accountType == AccountType.parent;
  bool get isPartner => profile?.accountType == AccountType.partner;
  bool get isCommercial => profile?.accountType == AccountType.commercial;
  List<ServiceOffer> get publishedServiceOffers => serviceOffers
      .where((item) => item.status == PublicationStatus.published)
      .toList();
  List<SupportDestination> get visibleSupportDestinations => supportDestinations
      .where(
        (item) => item.status == PublicationStatus.published && item.isVisible,
      )
      .toList();
  List<ArticleModel> get publishedArticles => articles
      .where((item) => item.status == PublicationStatus.published)
      .toList()
    ..sort(
      (left, right) =>
          (right.publishedAt ?? DateTime.fromMillisecondsSinceEpoch(0))
              .compareTo(
                  left.publishedAt ?? DateTime.fromMillisecondsSinceEpoch(0)),
    );
  List<ForumCategoryModel> get visibleForumCategories => forumCategories
      .where((item) => item.status == PublicationStatus.published)
      .toList()
    ..sort((left, right) => left.displayOrder.compareTo(right.displayOrder));
  List<ForumTopicTagModel> get visibleForumTopicTags => forumTopicTags
      .where((item) => item.status == PublicationStatus.published)
      .toList()
    ..sort((left, right) => left.displayOrder.compareTo(right.displayOrder));

  String resolve(LocalizedText text) => text.resolve(localeCode);

  void goToTab(int index) {
    final safeIndex = index.clamp(0, shellTabCount - 1);
    shellIndex = safeIndex;
    update();
  }

  void goToUniversitiesForField(String? fieldId) {
    universitiesInitialFieldId = fieldId;
    goToTab(StudentShellTab.universities);
  }

  void goToCommercialTab(int index) {
    commercialShellIndex = index.clamp(0, CommercialShellTab.count - 1);
    update();
  }

  void resetShell() {
    shellIndex = 0;
    commercialShellIndex = 0;
    update();
  }

  // ── Roadmap Management ───────────────────────────────────────────────────

  // ── Orientation progress persistence ──────────────────────────

  // ── Profile update ──────────────────────────────────────────

  // ── Search ──────────────────────────────────────────────────

  AppSnapshot get _snapshot => AppSnapshot(
        localeCode: localeCode,
        hasSeenIntro: hasSeenIntro,
        isGuestMode: isGuestMode,
        isAppLockEnabled: isAppLockEnabled,
        dataSaverEnabled: dataSaverEnabled,
        analyticsOptOut: analyticsOptOut,
        analyticsConsentDecided: analyticsConsentDecided,
        hasCompletedOnboarding: hasCompletedOnboarding,
        themeMode: themeMode,
        profile: profile,
        savedItems: _savedItems,
        savedItemTombstones: _savedItemTombstones,
        cases: _cases,
        orientationHistory: _orientationHistory,
        searchHistory: _searchHistory,
        pendingOrientationAnswers: _pendingOrientationAnswers,
        pendingOrientationQuestionIndex: pendingOrientationQuestionIndex,
        fields: const [],
        countries: const [],
        institutions: const [],
        programs: const [],
        scholarships: const [],
        purchasedCourseIds: _purchasedCourseIds,
        reviewCredits: _reviewCredits,
        completedRoadmapSteps: _completedRoadmapSteps,
        profileNeedsPush: _profileNeedsPush,
        pendingConsentKeys: _pendingConsentKeys,
        onboardingStep: onboardingStep,
        onboardingSkipped: onboardingSkipped,
        caseLastReadAt: _caseLastReadAt.map(
          (key, value) => MapEntry(key, value.toIso8601String()),
        ),
        reviewedCaseIds: _reviewedCaseIds,
      );

  void _persist() {
    unawaited(_repository.saveSnapshot(_snapshot));
  }
}

/// Decoded catalogue snapshot, built in a background isolate.
typedef DecodedCatalog = ({
  List<FieldModel> fields,
  List<CountryModel> countries,
  List<InstitutionModel> institutions,
  List<ProgramModel> programs,
  List<ScholarshipModel> scholarships,
});

/// Décode le catalogue en cache HORS du thread principal quand la plateforme
/// le permet.
///
/// `Isolate.run` n'existe pas sur le web : il y lève `UnsupportedError`, et le
/// démarrage web perdait tout le catalogue en cache. Sur le web
/// ([isWeb], `kIsWeb` par défaut — paramètre exposé pour les tests), le
/// décodage est donc fait de façon SYNCHRONE ; ailleurs il passe par
/// `compute`, qui lance un isolate.
Future<DecodedCatalog> decodeCachedCatalogInBackground(
  Map<String, String?> raws, {
  bool? isWeb,
}) async {
  if (isWeb ?? kIsWeb) return decodeCachedCatalog(raws);
  return compute(decodeCachedCatalog, raws);
}

/// Pure function (no plugin, no Get) so it can run in an isolate. A corrupt
/// or missing resource decodes to an empty list — the caller then falls back
/// to the bundled sample catalogue, as before.
DecodedCatalog decodeCachedCatalog(Map<String, String?> raws) {
  List<T> decode<T>(String key, T Function(Map<String, dynamic>) fromJson) {
    final raw = raws[key];
    if (raw == null) return <T>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <T>[];
      return decoded.whereType<Map<String, dynamic>>().map(fromJson).toList();
    } catch (_) {
      return <T>[];
    }
  }

  return (
    fields: decode('fields', FieldModel.fromJson),
    countries: decode('countries', CountryModel.fromJson),
    institutions: decode('institutions', InstitutionModel.fromJson),
    programs: decode('programs', ProgramModel.fromJson),
    scholarships: decode('scholarships', ScholarshipModel.fromJson),
  );
}
