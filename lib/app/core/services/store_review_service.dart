import 'package:flutter/foundation.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import '../utils/external_link.dart';
import 'remote_feature_flags.dart';

/// La fenêtre de notation du téléphone, derrière une couture pour les tests.
abstract interface class StoreReviewPrompt {
  Future<bool> isAvailable();
  Future<void> request();
}

class _PlatformStoreReviewPrompt implements StoreReviewPrompt {
  const _PlatformStoreReviewPrompt();

  @override
  Future<bool> isAvailable() => InAppReview.instance.isAvailable();

  @override
  Future<void> request() => InAppReview.instance.requestReview();
}

/// Noter l'application dans l'App Store ou Google Play.
///
/// Deux chemins, imposés par les règles des magasins :
/// - [maybeAsk] : la fenêtre du système, juste après une RÉUSSITE (bourse
///   suivie, module validé). Jamais à l'ouverture (Apple le déconseille),
///   jamais précédée d'une question (Google l'interdit). Le téléphone décide
///   de l'afficher ou non — trois fois par an au plus sur iPhone — et ne dit
///   pas à l'app si une note a été donnée ;
/// - [openStorePage] : la ligne « Noter l'application », toujours disponible,
///   qui ouvre la page du magasin. Un bouton ne doit pas appeler la fenêtre :
///   au-delà du quota, il ne se passerait rien.
abstract final class StoreReviewService {
  static const String _daysKey = '${AppConfig.storageNamespace}.review_days';
  static const String _askedKey =
      '${AppConfig.storageNamespace}.review_asked_at';

  /// Jours d'usage distincts avant la première demande.
  static const int minDaysOfUse = 2;

  /// Délai entre deux demandes : trois par an au plus.
  static const Duration minInterval = Duration(days: 122);

  /// Le temps de voir la réussite avant que la fenêtre n'arrive.
  static const Duration _settle = Duration(milliseconds: 1500);

  static final Uri _appStore =
      Uri.parse('https://apps.apple.com/app/id1128659292?action=write-review');
  static final Uri _playStore = Uri.parse(
      'https://play.google.com/store/apps/details?id=com.karatou.android');

  static StoreReviewPrompt _prompt = const _PlatformStoreReviewPrompt();

  @visibleForTesting
  static set debugPrompt(StoreReviewPrompt? prompt) =>
      _prompt = prompt ?? const _PlatformStoreReviewPrompt();

  @visibleForTesting
  static Uri storePage(TargetPlatform platform) =>
      platform == TargetPlatform.iOS ? _appStore : _playStore;

  /// Compte le jour d'usage courant. Ne lève jamais.
  static Future<void> recordUse({DateTime? now}) async {
    try {
      await _recordDay(
          await SharedPreferences.getInstance(), now ?? DateTime.now());
    } catch (error) {
      debugPrint('[StoreReview] skipped: $error');
    }
  }

  /// Après une réussite : demande une note si le moment s'y prête. Ne lève
  /// jamais ; `true` si la fenêtre a été demandée au système.
  static Future<bool> maybeAsk({DateTime? now}) async {
    try {
      if (!RemoteFeatureFlags.instance.storeReviewPromptEnabled) return false;
      final prefs = await SharedPreferences.getInstance();
      final today = now ?? DateTime.now();
      final days = await _recordDay(prefs, today);
      if (days < minDaysOfUse) return false;
      final askedAt = prefs.getInt(_askedKey);
      if (askedAt != null &&
          today.difference(DateTime.fromMillisecondsSinceEpoch(askedAt)) <
              minInterval) {
        return false;
      }
      if (!await _prompt.isAvailable()) return false;
      await prefs.setInt(_askedKey, today.millisecondsSinceEpoch);
      await Future<void>.delayed(_settle);
      await _prompt.request();
      return true;
    } catch (error) {
      debugPrint('[StoreReview] skipped: $error');
      return false;
    }
  }

  /// Ouvre la page de l'app dans le magasin du téléphone.
  static Future<bool> openStorePage() =>
      kpbOpenExternalUrl(storePage(defaultTargetPlatform));

  /// Garde les derniers jours d'usage distincts et rend leur nombre.
  static Future<int> _recordDay(SharedPreferences prefs, DateTime now) async {
    final day = '${now.year}-${now.month}-${now.day}';
    final days = prefs.getStringList(_daysKey) ?? const <String>[];
    if (days.contains(day) || days.length >= minDaysOfUse) {
      return days.length;
    }
    final next = [...days, day];
    await prefs.setStringList(_daysKey, next);
    return next.length;
  }
}
