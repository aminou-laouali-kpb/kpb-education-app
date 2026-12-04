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

/// Un texte servi facultatif : `null` s'il est absent ou vide (l'app retombe
/// alors sur son propre libellé).
LocalizedText? _courseOptionalText(Object? value) {
  if (value is! Map) return null;
  final text = LocalizedText.fromJson(Map<String, dynamic>.from(value));
  return text.fr.trim().isEmpty && text.en.trim().isEmpty ? null : text;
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
    this.partCount = 0,
    this.guideMediaId,
    this.trackTitle,
    this.trackIntro,
    this.trackRank,
    this.pendingLessonCount = 0,
  });

  final String id;
  final String slug;
  final String track;

  /// Titre, phrase d'introduction et rang de la famille, servis par le
  /// serveur : une famille que cette version de l'app ne connaît pas
  /// (l'anglais, demain une autre) s'affiche quand même correctement.
  final LocalizedText? trackTitle;
  final LocalizedText? trackIntro;
  final int? trackRank;

  /// Leçons dont la vidéo n'est pas encore en ligne (« N leçons à venir »).
  final int pendingLessonCount;
  final int? level;
  final bool isReserved;
  final CourseState state;
  final LocalizedText title;
  final LocalizedText description;
  final int lessonCount;
  final int totalDurationSeconds;

  /// Nombre de parties du cours (chacune se termine par un dialogue).
  final int partCount;

  /// Guide PDF à imprimer (empreinte du média), seulement si l'élève a accès.
  final String? guideMediaId;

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
        partCount: _courseInt(json['partCount']),
        guideMediaId: json['guideMediaId'] as String?,
        trackTitle: _courseOptionalText(json['trackTitle']),
        trackIntro: _courseOptionalText(json['trackIntro']),
        trackRank: json['trackRank'] is num
            ? (json['trackRank'] as num).toInt()
            : null,
        pendingLessonCount: _courseInt(json['pendingLessonCount']),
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
    this.partIndex = 0,
    this.partTitle = const LocalizedText(fr: '', en: ''),
    this.quiz = const <CourseQuizQuestion>[],
    this.typeLabel,
  });

  /// Libellé du type de leçon servi par le serveur (« Écoute », « Révision »…),
  /// pour les types que cette version de l'app ne connaît pas.
  final LocalizedText? typeLabel;

  final String id;
  final String slug;

  /// `vocab`, `grammar`, `dialogue`, `method`… (type du manifest).
  final String type;
  final int order;
  final LocalizedText title;
  final String youtubeVideoId;
  final int durationSeconds;

  /// Partie du cours (1, 2, …) et son titre (celui de son dialogue).
  final int partIndex;
  final LocalizedText partTitle;

  /// Questions du quiz de fin de leçon (souvent 3).
  final List<CourseQuizQuestion> quiz;

  factory CourseLesson.fromJson(Map<String, dynamic> json) {
    final part = json['part'] is Map
        ? Map<String, dynamic>.from(json['part'] as Map)
        : const <String, dynamic>{};
    final rawQuiz = json['quiz'];
    return CourseLesson(
      id: json['id'] as String? ?? '',
      slug: json['slug'] as String? ?? '',
      type: json['type'] as String? ?? 'lesson',
      order: _courseInt(json['order']),
      title: _courseText(json['title']),
      youtubeVideoId: json['youtubeVideoId'] as String? ?? '',
      durationSeconds: _courseInt(json['durationSeconds']),
      partIndex: _courseInt(part['index']),
      partTitle: _courseText(part['title']),
      typeLabel: _courseOptionalText(json['typeLabel']),
      quiz: rawQuiz is List
          ? rawQuiz
              .whereType<Map>()
              .map((q) =>
                  CourseQuizQuestion.fromJson(Map<String, dynamic>.from(q)))
              .where((q) => q.isPlayable)
              .toList(growable: false)
          : const <CourseQuizQuestion>[],
    );
  }
}

class CourseQuizChoice {
  const CourseQuizChoice({
    required this.id,
    required this.labelFr,
    this.hanzi,
    this.pinyin,
  });

  final String id;
  final String labelFr;
  final String? hanzi;
  final String? pinyin;

  factory CourseQuizChoice.fromJson(Map<String, dynamic> json) =>
      CourseQuizChoice(
        id: json['id'] as String? ?? '',
        labelFr: json['labelFr'] as String? ?? '',
        hanzi: json['hanzi'] as String?,
        pinyin: json['pinyin'] as String?,
      );
}

/// Une question de quiz : énoncé, phrase chinoise éventuelle (pinyin caché
/// jusqu'à la réponse pour les questions de lecture), sons lent et naturel
/// pour les questions d'écoute, choix, bonne réponse et explication.
class CourseQuizQuestion {
  const CourseQuizQuestion({
    required this.id,
    required this.mode,
    required this.promptFr,
    required this.choices,
    required this.correctChoiceId,
    required this.explanationFr,
    this.hanzi,
    this.pinyin,
    this.hidePinyin = false,
    this.audioSlow,
    this.audioNatural,
  });

  final String id;
  final String mode;
  final String promptFr;
  final String? hanzi;
  final String? pinyin;
  final bool hidePinyin;

  /// Empreintes SHA-256 des sons, servis par `/content/courses/media/<id>`.
  final String? audioSlow;
  final String? audioNatural;
  final List<CourseQuizChoice> choices;
  final String correctChoiceId;
  final String explanationFr;

  bool get isListening => mode == 'audio-only';
  bool get hasAudio => audioSlow != null || audioNatural != null;

  /// Jouable : au moins deux choix et la bonne réponse parmi eux.
  bool get isPlayable =>
      choices.length >= 2 && choices.any((c) => c.id == correctChoiceId);

  factory CourseQuizQuestion.fromJson(Map<String, dynamic> json) {
    final chinese = json['chinese'] is Map
        ? Map<String, dynamic>.from(json['chinese'] as Map)
        : const <String, dynamic>{};
    final audio = json['audio'] is Map
        ? Map<String, dynamic>.from(json['audio'] as Map)
        : const <String, dynamic>{};
    final rawChoices = json['choices'];
    return CourseQuizQuestion(
      id: json['id'] as String? ?? '',
      mode: json['mode'] as String? ?? 'multiple_choice',
      promptFr: json['promptFr'] as String? ?? '',
      hanzi: chinese['hanzi'] as String?,
      pinyin: chinese['pinyin'] as String?,
      hidePinyin: json['hidePinyin'] == true,
      audioSlow: audio['slow'] as String?,
      audioNatural: audio['natural'] as String?,
      choices: rawChoices is List
          ? rawChoices
              .whereType<Map>()
              .map((c) =>
                  CourseQuizChoice.fromJson(Map<String, dynamic>.from(c)))
              .toList(growable: false)
          : const <CourseQuizChoice>[],
      correctChoiceId: json['correctChoiceId'] as String? ?? '',
      explanationFr: json['explanationFr'] as String? ?? '',
    );
  }
}

/// Une partie du cours : ses leçons (dans l'ordre) et son quiz, qui reprend
/// les questions de toutes ses leçons.
class CoursePart {
  const CoursePart({
    required this.index,
    required this.title,
    required this.lessons,
  });

  final int index;
  final LocalizedText title;
  final List<CourseLesson> lessons;

  List<CourseQuizQuestion> get allQuestions =>
      [for (final l in lessons) ...l.quiz];

  /// Regroupe des leçons triées en parties, dans leur ordre d'apparition.
  static List<CoursePart> group(List<CourseLesson> lessons) {
    final parts = <CoursePart>[];
    for (final lesson in lessons) {
      if (parts.isEmpty || parts.last.index != lesson.partIndex) {
        parts.add(CoursePart(
          index: lesson.partIndex,
          title: lesson.partTitle,
          lessons: [lesson],
        ));
      } else {
        parts.last.lessons.add(lesson);
      }
    }
    return parts;
  }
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
