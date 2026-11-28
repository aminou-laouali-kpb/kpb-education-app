part of 'app_models.dart';

/// Catalogue « Cours » (HSK 1 → 4, puis d'autres cours vidéo), servi par
/// `GET /content/courses` et `GET /content/courses/:slug`, connexion requise.
///
/// Pas de prix : un cours est gratuit (`free`, tout élève connecté) ou réservé
/// (`granted`, ouvert par l'équipe KPB aux candidats bourse CSC). L'accès n'est
/// jamais vendu dans l'app (règle Apple 3.1.1).
enum CourseState {
  /// Publié et ouvert à cet élève : les leçons sont servies.
  available,

  /// Publié mais réservé, et cet élève n'a pas (ou plus) l'accès.
  locked,

  /// Annoncé « bientôt » : pas encore publié, aucune leçon.
  comingSoon;

  static CourseState parse(Object? value) => switch (value) {
        'available' => CourseState.available,
        'locked' => CourseState.locked,
        _ => CourseState.comingSoon,
      };
}

LocalizedText _courseText(Object? value) => value is Map
    ? LocalizedText.fromJson(Map<String, dynamic>.from(value))
    : const LocalizedText(fr: '', en: '');

int _courseInt(Object? value) => value is num ? value.toInt() : 0;

class CourseSummary {
  const CourseSummary({
    required this.id,
    required this.slug,
    required this.track,
    required this.level,
    required this.isReserved,
    required this.state,
    required this.title,
    required this.description,
    required this.lessonCount,
    required this.totalDurationSeconds,
  });

  final String id;
  final String slug;
  final String track;
  final int? level;
  final bool isReserved;
  final CourseState state;
  final LocalizedText title;
  final LocalizedText description;
  final int lessonCount;
  final int totalDurationSeconds;

  factory CourseSummary.fromJson(Map<String, dynamic> json) => CourseSummary(
        id: json['id'] as String? ?? '',
        slug: json['slug'] as String? ?? '',
        track: json['track'] as String? ?? 'hsk',
        level: json['level'] is num ? (json['level'] as num).toInt() : null,
        isReserved: json['access'] == 'granted',
        state: CourseState.parse(json['state']),
        title: _courseText(json['title']),
        description: _courseText(json['description']),
        lessonCount: _courseInt(json['lessonCount']),
        totalDurationSeconds: _courseInt(json['totalDurationSeconds']),
      );
}

class CourseLesson {
  const CourseLesson({
    required this.id,
    required this.slug,
    required this.type,
    required this.order,
    required this.title,
    required this.youtubeVideoId,
    required this.durationSeconds,
  });

  final String id;
  final String slug;

  /// `vocab`, `grammar`, `dialogue`, `method`… (type du manifest).
  final String type;
  final int order;
  final LocalizedText title;
  final String youtubeVideoId;
  final int durationSeconds;

  factory CourseLesson.fromJson(Map<String, dynamic> json) => CourseLesson(
        id: json['id'] as String? ?? '',
        slug: json['slug'] as String? ?? '',
        type: json['type'] as String? ?? 'lesson',
        order: _courseInt(json['order']),
        title: _courseText(json['title']),
        youtubeVideoId: json['youtubeVideoId'] as String? ?? '',
        durationSeconds: _courseInt(json['durationSeconds']),
      );
}

class CourseDetail {
  const CourseDetail({required this.course, required this.lessons});

  final CourseSummary course;

  /// Vide quand le cours est verrouillé ou annoncé : le serveur n'envoie les
  /// leçons qu'aux élèves qui y ont accès.
  final List<CourseLesson> lessons;

  factory CourseDetail.fromJson(Map<String, dynamic> json) {
    final rawLessons = json['lessons'];
    final lessons = rawLessons is List
        ? rawLessons
            .whereType<Map>()
            .map((l) => CourseLesson.fromJson(Map<String, dynamic>.from(l)))
            .where((l) => l.youtubeVideoId.isNotEmpty)
            .toList()
        : <CourseLesson>[];
    lessons.sort((a, b) => a.order.compareTo(b.order));
    return CourseDetail(
      course: CourseSummary.fromJson(
        Map<String, dynamic>.from(json['course'] as Map? ?? const {}),
      ),
      lessons: lessons,
    );
  }
}
