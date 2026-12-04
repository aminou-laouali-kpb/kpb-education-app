import { mkdirSync, mkdtempSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

import {
  assignParts,
  buildCourseBundle,
  defaultCourseAccess,
  parseCourseManifest,
  quizFromLessonFile,
} from './course-manifest.cli';

const l = (type: string, titleFr: string) => ({ type, titleFr, titleEn: titleFr });

describe('courses — découpage en parties', () => {
  it('une partie se termine par un dialogue et prend son titre', () => {
    const parts = assignParts([
      l('grammar', 'Fondations'),
      l('vocab', 'Salutations'),
      l('dialogue', 'Dialogue : Premier jour'),
      l('exam', 'Méthode'),
      l('vocab', 'Chiffres'),
      l('dialogue', 'Dialogue : À la cantine'),
      l('vocab', 'Reste'),
    ]).map((x) => [x.part.index, x.part.titleFr]);
    expect(parts).toEqual([
      [1, 'Premier jour'],
      [1, 'Premier jour'],
      [1, 'Premier jour'],
      [2, 'À la cantine'],
      [2, 'À la cantine'],
      [2, 'À la cantine'],
      [3, 'Reste'],
    ]);
  });

  it('un découpage explicite du manifest est gardé', () => {
    const part = { index: 7, titleFr: 'Sept', titleEn: 'Seven' };
    expect(assignParts([{ ...l('vocab', 'x'), part }])[0].part).toBe(part);
  });
});

describe('courses — quiz', () => {
  const lessonFile = {
    quiz: {
      questions: [
        {
          id: 'q1',
          mode: 'audio-only',
          hidePinyinBeforeReveal: true,
          promptFr: 'Qui est-ce ?',
          chinesePrompt: { hanzi: '他是我的朋友。', pinyin: 'Tā shì wǒ de péngyou.' },
          choices: [
            { id: 'A', labelFr: 'Son professeur' },
            { id: 'B', labelFr: 'Son ami', hanzi: '朋友', pinyin: 'péngyou' },
          ],
          correctChoiceId: 'B',
          explanationFr: 'Il dit 朋友.',
          narrationAnswerFr: 'ignoré',
        },
      ],
    },
  };

  it('convertit une question du fichier de leçon, avec ses sons', () => {
    const [q] = quizFromLessonFile(lessonFile, () => ({ slow: 'a'.repeat(64) }));
    expect(q).toEqual({
      id: 'q1',
      mode: 'audio-only',
      promptFr: 'Qui est-ce ?',
      chinese: { hanzi: '他是我的朋友。', pinyin: 'Tā shì wǒ de péngyou.' },
      hidePinyin: true,
      audio: { slow: 'a'.repeat(64) },
      choices: [
        { id: 'A', labelFr: 'Son professeur' },
        { id: 'B', labelFr: 'Son ami', hanzi: '朋友', pinyin: 'péngyou' },
      ],
      correctChoiceId: 'B',
      explanationFr: 'Il dit 朋友.',
    });
  });

  function bundleWith(quiz: unknown[], media: Record<string, unknown> = {}) {
    return {
      schemaVersion: 'kpb-course-bundle/1',
      modules: [
        {
          id: 'hsk-1',
          hskLevel: 1,
          titleFr: 'HSK 1',
          titleEn: 'HSK 1',
          lessons: [
            {
              slug: 'l0',
              order: 0,
              titleFr: 'a',
              titleEn: 'a',
              type: 'dialogue',
              durationSeconds: 100,
              youtubeVideoId: 'abcdefghijk',
              quiz,
            },
          ],
        },
      ],
      media,
    };
  }

  it('refuse une bonne réponse absente des choix et un son manquant', () => {
    const [q] = quizFromLessonFile(lessonFile, () => ({ slow: 'b'.repeat(64) }));
    const errors = parseCourseManifest(
      bundleWith([{ ...q, correctChoiceId: 'Z' }]),
    ).errors.join('\n');
    expect(errors).toMatch(/bonne réponse/);
    expect(errors).toMatch(/absent du fichier/);
  });

  it('accepte un quiz cohérent dont le son est dans le fichier', () => {
    const [q] = quizFromLessonFile(lessonFile, () => ({ slow: 'c'.repeat(64) }));
    const parsed = parseCourseManifest(
      bundleWith([q], { ['c'.repeat(64)]: { mime: 'audio/mp4', base64: 'AA==' } }),
    );
    expect(parsed.errors).toEqual([]);
    expect(parsed.courses[0].lessons[0].part).toEqual({ index: 1, titleFr: 'a', titleEn: 'a' });
  });

  it('bundle : lit leçons et sons du dossier du cours (encodeur factice)', () => {
    const root = mkdtempSync(join(tmpdir(), 'kpb-course-'));
    writeFileSync(
      join(root, 'manifest.json'),
      JSON.stringify(bundleWith([]).modules ? { modules: bundleWith([]).modules } : {}),
    );
    mkdirSync(join(root, 'lessons', 'hsk1'), { recursive: true });
    writeFileSync(join(root, 'lessons', 'hsk1', 'l0.json'), JSON.stringify(lessonFile));
    const clips = join(root, 'assets', 'audio', 'hsk1', 'l0', 'clips');
    mkdirSync(clips, { recursive: true });
    writeFileSync(join(clips, 'zh_q1_stim1.wav'), 'lent');
    writeFileSync(join(clips, 'zh_q1_stim2.wav'), 'naturel');
    mkdirSync(join(root, 'out', 'guide'), { recursive: true });
    writeFileSync(join(root, 'out', 'guide', 'Guide-HSK1-KPB.pdf'), '%PDF-guide');
    const { bundle, audioClips, missingLessonFiles } = buildCourseBundle(root, (p) =>
      Buffer.from(p),
    );
    expect(missingLessonFiles).toEqual([]);
    expect(audioClips).toBe(2);
    const parsed = parseCourseManifest(bundle);
    expect(parsed.errors).toEqual([]);
    const q = parsed.courses[0].lessons[0].quiz[0];
    expect(q.audio?.slow).toMatch(/^[a-f0-9]{64}$/);
    expect(q.audio?.natural).not.toBe(q.audio?.slow);
    const guide = parsed.courses[0].guideMediaId;
    expect(guide).toMatch(/^[a-f0-9]{64}$/);
    expect(parsed.media.get(guide!)?.mime).toBe('application/pdf');
  });
});

describe('courses — familles de cours (HSK, CSCA)', () => {
  const lesson = (slug: string, order: number) => ({
    slug,
    order,
    type: 'lesson',
    titleFr: slug,
    titleEn: slug,
    durationSeconds: 300,
    youtubeVideoId: 'AbCdEfGhIjK',
    part: { index: 1, titleFr: 'Méthode', titleEn: 'Method' },
  });

  it('un module sans track reste du HSK ; un module CSCA garde sa famille', () => {
    const parsed = parseCourseManifest({
      modules: [
        { id: 'hsk-1', hskLevel: 1, titleFr: 'HSK 1', titleEn: 'HSK 1', lessons: [lesson('a', 0)] },
        { id: 'csca-maths', track: 'csca', titleFr: 'Maths', titleEn: 'Maths', lessons: [lesson('b', 0)] },
      ],
    });
    expect(parsed.errors).toEqual([]);
    expect(parsed.courses.map((c) => [c.slug, c.track, c.level])).toEqual([
      ['hsk-1', 'hsk', 1],
      ['csca-maths', 'csca', null],
    ]);
  });

  it('refuse une famille mal écrite', () => {
    const parsed = parseCourseManifest({
      modules: [{ id: 'x-1', track: 'CSCA Maths', titleFr: 'x', titleEn: 'x', lessons: [lesson('a', 0)] }],
    });
    expect(parsed.errors.join('\n')).toMatch(/track invalide/);
  });

  it('seul le HSK 1 est gratuit à sa création ; le CSCA est réservé', () => {
    expect(defaultCourseAccess({ track: 'hsk', level: 1 })).toBe('free');
    expect(defaultCourseAccess({ track: 'hsk', level: 2 })).toBe('granted');
    expect(defaultCourseAccess({ track: 'csca', level: null })).toBe('granted');
  });

  it("anglais : les deux premiers cours sont gratuits, les suivants réservés", () => {
    expect(defaultCourseAccess({ track: 'english', level: 1 })).toBe('free');
    expect(defaultCourseAccess({ track: 'english', level: 2 })).toBe('free');
    expect(defaultCourseAccess({ track: 'english', level: 3 })).toBe('granted');
    expect(defaultCourseAccess({ track: 'english', level: null })).toBe('granted');
  });

  it("une leçon sans vidéo n'est acceptée qu'avec l'option ; un lien mal formé jamais", () => {
    const manifest = (youtubeVideoId: string) => ({
      modules: [
        {
          id: 'anglais-1',
          track: 'english',
          level: 1,
          titleFr: 'Anglais 1',
          titleEn: 'English 1',
          lessons: [
            { slug: 'l1', order: 1, titleFr: 'a', titleEn: 'a', durationSeconds: 60, youtubeVideoId },
          ],
        },
      ],
    });
    expect(parseCourseManifest(manifest('')).errors.join()).toMatch(/youtubeVideoId/);
    const allowed = parseCourseManifest(manifest(''), { allowMissingVideos: true });
    expect(allowed.errors).toEqual([]);
    expect(allowed.courses[0].lessons[0].youtubeVideoId).toBeNull();
    expect(
      parseCourseManifest(manifest('trop-court'), { allowMissingVideos: true }).errors.join(),
    ).toMatch(/youtubeVideoId/);
  });
});
