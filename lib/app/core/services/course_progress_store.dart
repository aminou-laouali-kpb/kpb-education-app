import 'package:shared_preferences/shared_preferences.dart';

/// Progression locale dans les cours vidéo : leçons vues et dernière leçon
/// ouverte, par cours. Sur le téléphone seulement (v1) ; la synchronisation
/// avec le compte viendra plus tard.
///
/// Clés : `course_progress.<slug>.seen` (liste de slugs de leçons) et
/// `course_progress.<slug>.last` (slug de la dernière leçon ouverte).
class CourseProgressStore {
  CourseProgressStore({Future<SharedPreferences> Function()? preferences})
      : _preferences = preferences ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _preferences;

  static String _seenKey(String courseSlug) =>
      'course_progress.$courseSlug.seen';
  static String _lastKey(String courseSlug) =>
      'course_progress.$courseSlug.last';

  Future<Set<String>> seenLessons(String courseSlug) async {
    final prefs = await _preferences();
    return (prefs.getStringList(_seenKey(courseSlug)) ?? const <String>[])
        .toSet();
  }

  Future<void> markSeen(String courseSlug, String lessonSlug) async {
    final prefs = await _preferences();
    final seen = (prefs.getStringList(_seenKey(courseSlug)) ?? <String>[])
        .toSet()
      ..add(lessonSlug);
    await prefs.setStringList(_seenKey(courseSlug), seen.toList()..sort());
  }

  static String _quizKey(String courseSlug, String quizKey) =>
      'course_progress.$courseSlug.quiz.$quizKey';

  /// Meilleur score (en %) d'un quiz : `lesson:<slug>` ou `part:<index>`.
  Future<int?> bestQuizScore(String courseSlug, String quizKey) async {
    final prefs = await _preferences();
    return prefs.getInt(_quizKey(courseSlug, quizKey));
  }

  /// Tous les meilleurs scores d'un cours, par clé de quiz.
  Future<Map<String, int>> quizScores(String courseSlug) async {
    final prefs = await _preferences();
    final prefix = 'course_progress.$courseSlug.quiz.';
    return {
      for (final key in prefs.getKeys().where((k) => k.startsWith(prefix)))
        key.substring(prefix.length): prefs.getInt(key) ?? 0,
    };
  }

  /// Garde le meilleur score ; renvoie le meilleur après enregistrement.
  Future<int> recordQuizScore(
    String courseSlug,
    String quizKey,
    int percent,
  ) async {
    final prefs = await _preferences();
    final previous = prefs.getInt(_quizKey(courseSlug, quizKey)) ?? -1;
    final best = percent > previous ? percent : previous;
    await prefs.setInt(_quizKey(courseSlug, quizKey), best);
    return best;
  }

  Future<String?> lastLesson(String courseSlug) async {
    final prefs = await _preferences();
    return prefs.getString(_lastKey(courseSlug));
  }

  Future<void> setLastLesson(String courseSlug, String lessonSlug) async {
    final prefs = await _preferences();
    await prefs.setString(_lastKey(courseSlug), lessonSlug);
  }
}
