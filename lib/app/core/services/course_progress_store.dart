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

  Future<String?> lastLesson(String courseSlug) async {
    final prefs = await _preferences();
    return prefs.getString(_lastKey(courseSlug));
  }

  Future<void> setLastLesson(String courseSlug, String lessonSlug) async {
    final prefs = await _preferences();
    await prefs.setString(_lastKey(courseSlug), lessonSlug);
  }
}
