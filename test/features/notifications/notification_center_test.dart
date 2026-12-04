// Centre de notifications (chantier G) :
//   · une icône et un appel à l'action par `kind` ;
//   · groupes « Aujourd'hui / Cette semaine / Plus tôt » ;
//   · le compte de non-lus du serveur alimente la cloche de l'accueil ;
//   · la ligne « Bourses que je suis : ouverture » n'apparaît que si le
//     serveur connaît le suivi (un backend plus ancien retirerait la clé) ;
//   · autorisation refusée → « Notifications coupées » + réglages ;
//   · « Nouvelles et offres de KPB par notification » : opt-in, désactivé par
//     défaut (chantier juridique 57, App Store 4.5.4).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:karatou/app/core/config/app_config.dart';
import 'package:karatou/app/core/controllers/app_controller.dart';
import 'package:karatou/app/core/models/app_models.dart';
import 'package:karatou/app/core/repositories/app_snapshot.dart';
import 'package:karatou/app/core/services/push_permission.dart';
import 'package:karatou/app/core/services/remote_feature_flags.dart';
import 'package:karatou/app/core/ui/skeleton.dart';
import 'package:karatou/app/features/notifications/notifications_screen.dart';

import '../../widget_test_helpers.dart';

class _FixedPermission implements PushPermission {
  _FixedPermission(this.value);

  final PushPermissionStatus value;
  int settingsOpened = 0;

  @override
  Future<PushPermissionStatus> status() async => value;

  @override
  Future<PushPermissionStatus> request() async => value;

  @override
  Future<bool> openSettings() async {
    settingsOpened++;
    return true;
  }
}

Map<String, dynamic> _row(
  String id,
  String kind,
  DateTime createdAt, {
  String route = '/scholarships/chevening',
  bool read = false,
}) =>
    <String, dynamic>{
      'id': id,
      'kind': kind,
      'title': 'Titre $id',
      'body': 'Corps $id',
      'route': route,
      'data': <String, dynamic>{'scholarshipId': 'chevening'},
      'readAt': read ? createdAt.toIso8601String() : null,
      'createdAt': createdAt.toIso8601String(),
    };

Future<MockApiClient> _pump(
  WidgetTester tester, {
  List<Map<String, dynamic>> rows = const [],
  int unread = 0,
  bool unreadRouteExists = false,
  Future<Map<String, dynamic>> Function()? fetch,
  UserProfile? profile,
}) async {
  tester.view.physicalSize = const Size(1080, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  final api = MockApiClient();
  when(() => api.fetchUserNotifications(any())).thenAnswer(
    (_) =>
        fetch?.call() ??
        Future.value(<String, dynamic>{'items': rows, 'unreadCount': unread}),
  );
  if (unreadRouteExists) {
    when(() => api.fetchUnreadNotificationCount())
        .thenAnswer((_) async => unread);
  }
  await pumpTestApp(
    tester,
    child: const NotificationsScreen(),
    mockApiClient: api,
    enableRemoteSync: true,
    initialSnapshot: AppSnapshot(
      localeCode: 'fr',
      hasCompletedOnboarding: true,
      profile: profile ?? createTestProfile(),
    ),
  );
  return api;
}

void main() {
  setUp(() {
    resetGetxSingleton();
    RemoteFeatureFlags.resetForTest();
  });
  tearDown(() {
    PushPermission.debugOverride = null;
    AppConfig.enableRemoteSyncOverride = null;
    RemoteFeatureFlags.resetForTest();
    resetGetxSingleton();
  });

  group('notificationKindStyle', () {
    test('une icône et un appel à l\'action par famille', () {
      final opened = notificationKindStyle('scholarship_opened');
      expect(opened.icon, Icons.lock_open_rounded);
      expect(opened.ctaKey, 'notif_cta_open_scholarship');

      expect(
        notificationKindStyle('scholarship_opened', variant: 'dates_confirmed')
            .icon,
        Icons.event_available_rounded,
      );
      expect(notificationKindStyle('scholarship_opened_bundle').ctaKey,
          'notif_cta_open_followed');
      expect(
          notificationKindStyle('deadline_reminder').icon, Icons.alarm_rounded);
      expect(notificationKindStyle('case_milestone').ctaKey, 'notif_cta_case');
      expect(notificationKindStyle('counselor_message').ctaKey,
          'notif_cta_message');
      expect(notificationKindStyle('assist_bridge').ctaKey,
          'notif_cta_assist_bridge');
      expect(notificationKindStyle('assist_bridge').icon,
          Icons.support_agent_rounded);
      expect(notificationKindStyle('famille_future').icon,
          Icons.notifications_none_rounded,
          reason: 'un kind inconnu garde un rendu neutre');
    });
  });

  test('groupes : aujourd\'hui, cette semaine, plus tôt', () {
    final now = DateTime(2026, 10, 14, 15);
    expect(notificationAgeGroup(DateTime(2026, 10, 14, 1), now: now),
        NotificationAgeGroup.today);
    expect(notificationAgeGroup(DateTime(2026, 10, 13, 23), now: now),
        NotificationAgeGroup.thisWeek);
    expect(notificationAgeGroup(DateTime(2026, 10, 8, 9), now: now),
        NotificationAgeGroup.thisWeek);
    expect(notificationAgeGroup(DateTime(2026, 10, 7, 9), now: now),
        NotificationAgeGroup.earlier);
  });

  testWidgets('le fil est groupé, chaque ligne porte son appel à l\'action',
      (tester) async {
    final now = DateTime.now();
    await _pump(tester, unread: 2, rows: [
      _row('a', 'scholarship_opened', now),
      _row('b', 'deadline_reminder', now.subtract(const Duration(days: 2))),
      _row('c', 'scholarship_opened', now.subtract(const Duration(days: 30)),
          read: true),
    ]);

    double y(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(find.text('notifications_group_today'), findsOneWidget);
    expect(find.text('notifications_group_week'), findsOneWidget);
    expect(find.text('notifications_group_earlier'), findsOneWidget);
    expect(y('notifications_group_today'), lessThan(y('Titre a')));
    expect(y('Titre a'), lessThan(y('notifications_group_week')));
    expect(y('notifications_group_week'), lessThan(y('Titre b')));
    expect(y('Titre b'), lessThan(y('notifications_group_earlier')));
    expect(y('notifications_group_earlier'), lessThan(y('Titre c')));

    expect(find.text('notif_cta_open_scholarship'), findsNWidgets(2));
    expect(find.text('notif_cta_deadline'), findsOneWidget);
    expect(find.byIcon(Icons.alarm_rounded), findsOneWidget);

    // Le compte du serveur fait foi pour la cloche de l'accueil.
    expect(Get.find<AppController>().serverUnreadNotifications, 2);
  });

  testWidgets(
      'premier chargement : un squelette (KpbAsyncView), jamais un « Aucune '
      'notification » prématuré', (tester) async {
    // Animations coupées : le squelette ne pulse pas, `pumpAndSettle` rend la
    // main pendant que le fil serveur est encore en route.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final pending = Completer<Map<String, dynamic>>();
    await _pump(tester, fetch: () => pending.future);

    expect(find.byType(KpbSkeletonList), findsOneWidget);
    expect(find.text('notifications_empty_title'), findsNothing);
    // Les préférences restent accessibles pendant le chargement.
    expect(find.text('notifications_push_section'), findsOneWidget);

    pending.complete(<String, dynamic>{'items': <dynamic>[], 'unreadCount': 0});
    await tester.pumpAndSettle();

    expect(find.byType(KpbSkeletonList), findsNothing);
    expect(find.text('notifications_empty_title'), findsOneWidget);
  });

  testWidgets('« Tout marquer comme lu » éteint le badge serveur',
      (tester) async {
    final api = await _pump(tester, unread: 1, rows: [
      _row('a', 'scholarship_opened', DateTime.now()),
    ]);
    when(() => api.markAllUserNotificationsRead()).thenAnswer((_) async {});

    await tester.tap(find.text('notifications_mark_all_read'));
    await tester.pumpAndSettle();

    expect(Get.find<AppController>().serverUnreadNotifications, 0);
  });

  testWidgets('tirer pour rafraîchir recharge le fil', (tester) async {
    final api = await _pump(tester, rows: const []);
    clearInteractions(api);
    when(() => api.fetchUserNotifications(any())).thenAnswer(
      (_) async => <String, dynamic>{
        'items': [_row('n', 'scholarship_opened', DateTime.now())],
        'unreadCount': 1,
      },
    );

    // Pas d'`await` : la future ne se termine qu'une fois l'animation jouée.
    unawaited(tester
        .state<RefreshIndicatorState>(find.byType(RefreshIndicator))
        .show());
    await tester.pumpAndSettle();

    verify(() => api.fetchUserNotifications(any())).called(1);
    expect(find.text('Titre n'), findsOneWidget);
  });

  testWidgets(
      'ligne « Bourses que je suis : ouverture » : absente sur un backend '
      'antérieur', (tester) async {
    await _pump(tester);
    expect(find.text('followed_scholarship_pref_title'), findsNothing);
  });

  testWidgets('… présente quand le serveur sert le badge (chantier C)',
      (tester) async {
    await _pump(tester, unreadRouteExists: true);
    expect(find.text('followed_scholarship_pref_title'), findsOneWidget);
  });

  testWidgets(
      'ligne « Suggestions de l\'équipe KPB » : absente tant que le serveur '
      'n\'est pas en mode on', (tester) async {
    await _pump(tester);
    expect(find.text('assist_bridge_pref_title'), findsNothing);
  });

  testWidgets('… présente drapeau `assistBridge` ouvert', (tester) async {
    RemoteFeatureFlags.instance
        .debugSetFeaturesForTest(const <String, bool>{'assistBridge': true});
    await _pump(tester);
    expect(find.text('assist_bridge_pref_title'), findsOneWidget);
    expect(find.text('assist_bridge_pref_subtitle'), findsOneWidget);
  });

  testWidgets(
      'lignes « Nouvelles bourses » et « Rendez-vous du jour » : absentes '
      'tant que le serveur n\'a pas allumé ces envois', (tester) async {
    await _pump(tester);
    expect(find.text('new_scholarship_pref_title'), findsNothing);
    expect(find.text('daily_content_pref_title'), findsNothing);
  });

  testWidgets('… chacune présente quand son drapeau est ouvert',
      (tester) async {
    RemoteFeatureFlags.instance.debugSetFeaturesForTest(
        const <String, bool>{'newScholarshipAlerts': true});
    await _pump(tester);
    expect(find.text('new_scholarship_pref_title'), findsOneWidget);
    expect(find.text('new_scholarship_pref_subtitle'), findsOneWidget);
    expect(find.text('daily_content_pref_title'), findsNothing);
  });

  testWidgets('… « Rendez-vous du jour » drapeau `dailyContent` ouvert',
      (tester) async {
    RemoteFeatureFlags.instance
        .debugSetFeaturesForTest(const <String, bool>{'dailyContent': true});
    await _pump(tester);
    expect(find.text('daily_content_pref_title'), findsOneWidget);
    expect(find.text('daily_content_pref_subtitle'), findsOneWidget);
    expect(find.text('new_scholarship_pref_title'), findsNothing);
  });

  testWidgets(
      'une suggestion `assist_bridge` du fil : son appel à l\'action, et au '
      'tap la feuille (pas une page)', (tester) async {
    final api = await _pump(tester, unread: 1, rows: [
      <String, dynamic>{
        ..._row('p', 'assist_bridge', DateTime.now(),
            route: '/scholarship-match'),
        'data': <String, dynamic>{
          'needId': 'scholarship_match',
          'feature': 'scholarship_match',
          'eventId': 'ev_9',
          'whatsapp': 'kpb',
        },
      },
    ]);
    when(() => api.markUserNotificationRead(any())).thenAnswer((_) async {});
    when(() => api.reportAssistBridgeAction(any(), any()))
        .thenAnswer((_) async {});
    expect(find.text('notif_cta_assist_bridge'), findsOneWidget);
    await tester.tap(find.text('Titre p'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('assist-bridge-sheet')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('assist-bridge-later')));
    await tester.pumpAndSettle();
    verify(() => api.reportAssistBridgeAction('ev_9', 'dismissed')).called(1);
  });

  // Chantier juridique 57 (App Store 4.5.4) : le push promotionnel est un
  // OPT-IN explicite, désactivé par défaut, retirable à tout moment.
  testWidgets(
      'ligne « Nouvelles et offres de KPB par notification » : absente sur un '
      'serveur qui ne connaît pas l\'opt-in', (tester) async {
    await _pump(tester);
    expect(find.text('kpb_promotions_pref_title'), findsNothing);
  });

  testWidgets(
      '… présente, DÉSACTIVÉE par défaut ; l\'activer pose l\'opt-in et lève '
      'la coupure, la couper le retire', (tester) async {
    await _pump(
      tester,
      profile: createTestProfile().copyWith(
        promotionsEmailOptIn: false,
        promotionsPushOptIn: false,
        disabledNotificationTypes: const ['kpb_promotions'],
      ),
    );
    final toggle = find.byKey(const ValueKey<String>('notif-promotions-push'));
    expect(find.text('kpb_promotions_pref_title'), findsOneWidget);
    expect(tester.widget<Switch>(toggle).value, isFalse);

    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    final controller = Get.find<AppController>();
    expect(controller.profile!.promotionsPushOptIn, isTrue);
    expect(controller.profile!.disabledNotificationTypes,
        isNot(contains('kpb_promotions')));
    expect(tester.widget<Switch>(toggle).value, isTrue);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(controller.profile!.promotionsPushOptIn, isFalse);
    expect(tester.widget<Switch>(toggle).value, isFalse);
  });

  // Audit 57, F14 : le lecteur d'écran lit le consentement ET son état sur
  // l'interrupteur, pas « Interrupteur, désactivé » tout court.
  testWidgets('interrupteur promotionnel : libellé et état lus ensemble',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      profile: createTestProfile().copyWith(
        promotionsEmailOptIn: false,
        promotionsPushOptIn: false,
      ),
    );
    final toggle = find.byKey(const ValueKey<String>('notif-promotions-push'));
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    final node = tester.getSemantics(toggle);
    expect(node.label, contains('kpb_promotions_pref_title'));
    expect(node.label, contains('kpb_promotions_pref_subtitle'));
    expect(node, isSemantics(hasToggledState: true, isToggled: false));
    semantics.dispose();
  });

  testWidgets('autorisation refusée : « Notifications coupées » + réglages',
      (tester) async {
    final permission = _FixedPermission(PushPermissionStatus.denied);
    PushPermission.debugOverride = permission;
    await _pump(tester);

    expect(find.text('push_denied_title'), findsOneWidget);
    await tester.tap(find.text('notifications_push_settings_action'));
    await tester.pumpAndSettle();
    expect(permission.settingsOpened, 1);
  });

  testWidgets('autorisation accordée : plus de bouton « Activer »',
      (tester) async {
    PushPermission.debugOverride =
        _FixedPermission(PushPermissionStatus.granted);
    await _pump(tester);

    expect(find.text('notifications_push_granted_title'), findsOneWidget);
    expect(find.text('notifications_push_enable_action'), findsNothing);
  });
}
