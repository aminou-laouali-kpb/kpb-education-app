/**
 * Titres des familles de cours et libellés des types de leçon, servis par le
 * serveur : une nouvelle famille (l'anglais, demain une autre) ou un nouveau
 * type de leçon s'affiche correctement dans une app DÉJÀ publiée, sans
 * nouvelle version. L'app garde ses propres textes en repli.
 *
 * Une famille ou un type inconnu ici renvoie `null` : l'app retombe alors sur
 * son libellé générique (« Autres cours », « Leçon »).
 */
export type CourseLabel = { fr: string; en: string };

export interface CourseTrackInfo {
  title: CourseLabel;
  /** Phrase d'introduction sous le titre de la famille (facultative). */
  intro: CourseLabel | null;
  /** Rang d'affichage : les familles sont rangées du plus petit au plus grand. */
  rank: number;
}

export const COURSE_TRACKS: Readonly<Record<string, CourseTrackInfo>> = {
  hsk: {
    title: { fr: 'Chinois · HSK', en: 'Chinese · HSK' },
    intro: null,
    rank: 0,
  },
  csca: {
    title: { fr: 'Test CSCA', en: 'CSCA test' },
    intro: null,
    rank: 1,
  },
  english: {
    title: { fr: 'Anglais', en: 'English' },
    intro: {
      fr: 'Des bases jusqu’aux tests Duolingo, TOEFL et IELTS.',
      en: 'From the basics to the Duolingo, TOEFL and IELTS tests.',
    },
    rank: 2,
  },
};

export const LESSON_TYPE_LABELS: Readonly<Record<string, CourseLabel>> = {
  lesson: { fr: 'Leçon', en: 'Lesson' },
  vocab: { fr: 'Vocabulaire', en: 'Vocabulary' },
  grammar: { fr: 'Grammaire', en: 'Grammar' },
  dialogue: { fr: 'Dialogue', en: 'Dialogue' },
  exam: { fr: 'Méthode d’examen', en: 'Exam method' },
  method: { fr: 'Méthode d’examen', en: 'Exam method' },
  mock_exam: { fr: 'Examen blanc', en: 'Mock exam' },
  listening: { fr: 'Écoute', en: 'Listening' },
  reading: { fr: 'Lecture', en: 'Reading' },
  speaking: { fr: 'Expression orale', en: 'Speaking' },
  writing: { fr: 'Expression écrite', en: 'Writing' },
  pronunciation: { fr: 'Prononciation', en: 'Pronunciation' },
  review: { fr: 'Révision', en: 'Review' },
  exercise: { fr: 'Exercices', en: 'Exercises' },
  cours: { fr: 'Leçon', en: 'Lesson' },
  quiz: { fr: 'Quiz', en: 'Quiz' },
  test: { fr: 'Test', en: 'Test' },
  'exam-task': { fr: 'Épreuve d’examen', en: 'Exam task' },
};

export function courseTrackInfo(track: string): CourseTrackInfo | null {
  return Object.prototype.hasOwnProperty.call(COURSE_TRACKS, track)
    ? COURSE_TRACKS[track]
    : null;
}

export function lessonTypeLabel(type: string): CourseLabel | null {
  return Object.prototype.hasOwnProperty.call(LESSON_TYPE_LABELS, type)
    ? LESSON_TYPE_LABELS[type]
    : null;
}
