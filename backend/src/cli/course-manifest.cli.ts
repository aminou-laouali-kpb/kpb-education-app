import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { loadEnvFile } from 'node:process';

import { Prisma, PrismaClient } from '@prisma/client';

import { adaptEnglishManifest } from './english-course-manifest';

/**
 * Catalogue « Cours » — deux commandes.
 *
 * 1. `courses:bundle -- <dossier-du-cours> <sortie.json>` (sur le Mac, ffmpeg
 *    requis) : lit `manifest.json`, les fichiers de leçons
 *    (`lessons/<hsk1>/<slug>.json`) et les sons des quiz
 *    (`assets/audio/<hsk1>/<slug>/clips/zh_<q>_stim1|2.wav`), et produit UN
 *    fichier « kpb-course-bundle/1 » : leçons, parties, quiz, sons compressés.
 *
 * 2. `courses:import -- <bundle.json | manifest.json> [--apply]` (sur le
 *    serveur) : charge ce fichier dans la base. Aperçu par défaut.
 *
 * Règles de l'import :
 * - tout est vérifié AVANT la première écriture : une leçon invalide (sans
 *   identifiant YouTube, titre vide, durée nulle, slug en double, question de
 *   quiz incohérente, son manquant) fait refuser l'import entier ;
 * - un cours nouveau arrive en BROUILLON, invisible des élèves ; son accès par
 *   défaut est `free` pour le niveau 1, `granted` (réservé) au-delà ;
 * - un cours existant garde son statut, son « bientôt » et son accès : ce sont
 *   des décisions prises dans l'admin, qu'un import ne défait pas ;
 * - les leçons sont mises à jour par slug ; celles qui ont disparu du fichier
 *   sont supprimées ;
 * - un cours PUBLIÉ ne peut pas se retrouver sans leçon.
 *
 * Parties : une partie se termine par une leçon de type `dialogue` (rythme du
 * cours : vocabulaire, vocabulaire, grammaire, dialogue). Elle prend le titre
 * de son dialogue. Un `part: { index, titleFr, titleEn }` explicite sur une
 * leçon du manifest l'emporte.
 */

export const BUNDLE_SCHEMA = 'kpb-course-bundle/1';
const YOUTUBE_ID = /^[A-Za-z0-9_-]{11}$/;
const TRACK = /^[a-z0-9-]{2,30}$/;

/**
 * Accès d'un cours qui arrive pour la première fois : le niveau 1 du HSK et
 * les deux premiers cours d'anglais sont gratuits ; tout le reste (HSK 2+,
 * CSCA, anglais 3+…) est réservé, ouvert par l'équipe. L'admin peut ensuite
 * changer ce choix ; un import ne le défait pas.
 */
export function defaultCourseAccess(
  course: Pick<ManifestCourse, 'track' | 'level'>,
): 'free' | 'granted' {
  if (course.track === 'hsk') return (course.level ?? 1) <= 1 ? 'free' : 'granted';
  if (course.track === 'english') {
    return course.level !== null && course.level <= 2 ? 'free' : 'granted';
  }
  return 'granted';
}
const MEDIA_ID = /^[a-f0-9]{64}$/;

export interface QuizChoice {
  id: string;
  labelFr: string;
  hanzi?: string;
  pinyin?: string;
}

export interface QuizQuestion {
  id: string;
  /** `audio-only`, `hanzi-only`, `context`, `multiple_choice`. */
  mode: string;
  promptFr: string;
  chinese?: { hanzi: string; pinyin: string };
  /** Pinyin caché jusqu'à la réponse (lecture des caractères). */
  hidePinyin: boolean;
  /** Empreintes des sons (lent 0,82×, naturel 0,98×) dans `media`. */
  audio?: { slow?: string; natural?: string };
  choices: QuizChoice[];
  correctChoiceId: string;
  explanationFr: string;
}

export interface LessonPart {
  index: number;
  titleFr: string;
  titleEn: string;
}

export interface ManifestLesson {
  slug: string;
  order: number;
  titleFr: string;
  titleEn: string;
  type: string;
  durationSeconds: number;
  /** `null` : vidéo pas encore en ligne (import `--allow-missing-videos`). */
  youtubeVideoId: string | null;
  part?: LessonPart;
  quiz: QuizQuestion[];
}

export interface ManifestCourse {
  slug: string;
  /** Famille du cours : `hsk` (chinois) par défaut, `csca` (test CSCA)… */
  track: string;
  level: number | null;
  order: number;
  titleFr: string;
  titleEn: string;
  descriptionFr: string;
  descriptionEn: string;
  /** Empreinte du guide PDF dans `media`, s'il y en a un. */
  guideMediaId: string | null;
  lessons: ManifestLesson[];
}

function text(value: unknown): string {
  return typeof value === 'string' ? value.trim() : '';
}

function record(value: unknown): Record<string, unknown> {
  return value && typeof value === 'object' && !Array.isArray(value)
    ? (value as Record<string, unknown>)
    : {};
}

const DIALOGUE_PREFIX = /^dialogue\s*:\s*/i;

/**
 * Découpe une suite de leçons (déjà triée) en parties. Une partie se termine
 * par un dialogue ; son titre est celui du dialogue sans le préfixe
 * « Dialogue : ». Une partie sans dialogue (fin de cours) prend le titre de sa
 * première leçon. Les `part` explicites sont gardés tels quels.
 */
export function assignParts<
  T extends { type: string; titleFr: string; titleEn: string; part?: LessonPart },
>(lessons: T[]): Array<T & { part: LessonPart }> {
  if (lessons.every((l) => l.part)) {
    return lessons as Array<T & { part: LessonPart }>;
  }
  const groups: T[][] = [];
  let current: T[] = [];
  for (const lesson of lessons) {
    current.push(lesson);
    if (lesson.type === 'dialogue') {
      groups.push(current);
      current = [];
    }
  }
  if (current.length) groups.push(current);
  return groups.flatMap((group, i) => {
    const anchor = group.find((l) => l.type === 'dialogue') ?? group[0];
    const part: LessonPart = {
      index: i + 1,
      titleFr: anchor.titleFr.replace(DIALOGUE_PREFIX, ''),
      titleEn: anchor.titleEn.replace(DIALOGUE_PREFIX, ''),
    };
    return group.map((l) => ({ ...l, part: l.part ?? part }));
  });
}

/** Convertit le quiz d'un fichier de leçon (schéma 2.0.0) au format de l'app. */
export function quizFromLessonFile(
  lessonFile: unknown,
  audioFor: (questionId: string) => QuizQuestion['audio'] | undefined = () => undefined,
): QuizQuestion[] {
  const questions = record(record(lessonFile).quiz).questions;
  if (!Array.isArray(questions)) return [];
  return questions.map((raw) => {
    const q = record(raw);
    const prompt = record(q.chinesePrompt);
    const id = text(q.id);
    const hanzi = text(prompt.hanzi);
    const audio = audioFor(id);
    return {
      id,
      mode: text(q.mode) || 'multiple_choice',
      promptFr: text(q.promptFr),
      ...(hanzi ? { chinese: { hanzi, pinyin: text(prompt.pinyin) } } : {}),
      hidePinyin: q.hidePinyinBeforeReveal === true,
      ...(audio && (audio.slow || audio.natural) ? { audio } : {}),
      choices: (Array.isArray(q.choices) ? q.choices : []).map((c) => {
        const choice = record(c);
        const choiceHanzi = text(choice.hanzi);
        return {
          id: text(choice.id),
          labelFr: text(choice.labelFr),
          ...(choiceHanzi ? { hanzi: choiceHanzi, pinyin: text(choice.pinyin) } : {}),
        };
      }),
      correctChoiceId: text(q.correctChoiceId),
      explanationFr: text(q.explanationFr),
    };
  });
}

function quizErrors(where: string, quiz: QuizQuestion[], media: Set<string> | null): string[] {
  const errors: string[] = [];
  const ids = new Set<string>();
  for (const q of quiz) {
    const qw = `${where} / quiz ${q.id || '?'}`;
    if (!q.id || ids.has(q.id)) errors.push(`${qw} : identifiant vide ou en double`);
    ids.add(q.id);
    if (!q.promptFr) errors.push(`${qw} : énoncé vide`);
    if (q.choices.length < 2) errors.push(`${qw} : moins de deux choix`);
    if (q.choices.some((c) => !c.id || (!c.labelFr && !c.hanzi))) {
      errors.push(`${qw} : choix sans identifiant ou sans libellé`);
    }
    if (!q.choices.some((c) => c.id === q.correctChoiceId)) {
      errors.push(`${qw} : la bonne réponse n'est pas parmi les choix`);
    }
    if (q.mode === 'audio-only' && !q.audio && !q.chinese) {
      errors.push(`${qw} : question d'écoute sans son ni phrase`);
    }
    for (const ref of [q.audio?.slow, q.audio?.natural]) {
      if (ref === undefined) continue;
      if (!MEDIA_ID.test(ref)) errors.push(`${qw} : référence de son invalide`);
      else if (media && !media.has(ref)) errors.push(`${qw} : son ${ref.slice(0, 8)}… absent du fichier`);
    }
  }
  return errors;
}

/** Lit et valide un manifest ou un bundle ; renvoie les cours ou les erreurs. */
export function parseCourseManifest(
  raw: unknown,
  { allowMissingVideos = false }: { allowMissingVideos?: boolean } = {},
): {
  courses: ManifestCourse[];
  version: string | null;
  media: Map<string, { mime: string; base64: string }>;
  errors: string[];
} {
  const errors: string[] = [];
  const root = record(raw);
  const media = new Map<string, { mime: string; base64: string }>();
  for (const [id, value] of Object.entries(record(root.media))) {
    const m = record(value);
    if (!MEDIA_ID.test(id) || !text(m.mime) || !text(m.base64)) {
      errors.push(`media ${id.slice(0, 8)}… : entrée invalide`);
      continue;
    }
    media.set(id, { mime: text(m.mime), base64: text(m.base64) });
  }
  const isBundle = text(root.schemaVersion) === BUNDLE_SCHEMA;
  const modules = Array.isArray(root.modules) ? root.modules : null;
  if (!modules) return { courses: [], version: null, media, errors: ['manifest : « modules » absent'] };
  const version = text(root.generatedAt) || text(root.schemaVersion) || null;
  const courses: ManifestCourse[] = [];
  const courseSlugs = new Set<string>();

  modules.forEach((rawModule, moduleIndex: number) => {
    const m = record(rawModule);
    const slug = text(m.id);
    const where = `module ${slug || `#${moduleIndex}`}`;
    if (!/^[a-z0-9-]{2,60}$/.test(slug)) errors.push(`${where} : id invalide`);
    if (courseSlugs.has(slug)) errors.push(`${where} : id en double`);
    courseSlugs.add(slug);
    const titleFr = text(m.titleFr);
    const titleEn = text(m.titleEn);
    if (!titleFr || !titleEn) errors.push(`${where} : titre FR ou EN vide`);
    const lessonsRaw = Array.isArray(m.lessons) ? m.lessons : [];
    const lessonSlugs = new Set<string>();
    const lessons: ManifestLesson[] = [];
    lessonsRaw.forEach((rawLesson) => {
      const l = record(rawLesson);
      const lslug = text(l.slug);
      const lw = `${where} / leçon ${lslug || '?'}`;
      if (!lslug) errors.push(`${lw} : slug vide`);
      if (lessonSlugs.has(lslug)) errors.push(`${lw} : slug en double`);
      lessonSlugs.add(lslug);
      // Sans `--allow-missing-videos`, toute leçon doit avoir sa vidéo. Avec,
      // une leçon SANS identifiant est acceptée (« à venir », non servie aux
      // élèves) ; un identifiant présent mais mal formé reste refusé.
      const rawVideoId = text(l.youtubeVideoId);
      const youtubeVideoId = rawVideoId || null;
      if (rawVideoId ? !YOUTUBE_ID.test(rawVideoId) : !allowMissingVideos) {
        errors.push(`${lw} : youtubeVideoId absent ou invalide`);
      }
      const order = Number(l.order);
      if (!Number.isInteger(order) || order < 0) errors.push(`${lw} : ordre invalide`);
      const durationSeconds = Math.round(Number(l.durationSeconds));
      if (!Number.isFinite(durationSeconds) || durationSeconds <= 0) {
        errors.push(`${lw} : durée invalide`);
      }
      const ltitleFr = text(l.titleFr);
      const ltitleEn = text(l.titleEn);
      if (!ltitleFr || !ltitleEn) errors.push(`${lw} : titre FR ou EN vide`);
      const rawPart = record(l.part);
      const partIndex = Number(rawPart.index);
      const part =
        Number.isInteger(partIndex) && partIndex > 0
          ? {
              index: partIndex,
              titleFr: text(rawPart.titleFr),
              titleEn: text(rawPart.titleEn) || text(rawPart.titleFr),
            }
          : undefined;
      const quiz = (Array.isArray(l.quiz) ? l.quiz : []) as QuizQuestion[];
      errors.push(...quizErrors(lw, quiz, isBundle ? new Set(media.keys()) : null));
      lessons.push({
        slug: lslug,
        order,
        titleFr: ltitleFr,
        titleEn: ltitleEn,
        type: text(l.type) || 'lesson',
        durationSeconds,
        youtubeVideoId,
        ...(part ? { part } : {}),
        quiz,
      });
    });
    const level = Number(m.hskLevel ?? m.level);
    const track = text(m.track) || 'hsk';
    if (!TRACK.test(track)) errors.push(`${where} : track invalide`);
    lessons.sort((a, b) => a.order - b.order);
    const guide = text(m.guideMediaId);
    if (guide && (!MEDIA_ID.test(guide) || (isBundle && !media.has(guide)))) {
      errors.push(`${where} : guide PDF absent du fichier`);
    }
    courses.push({
      slug,
      track,
      level: Number.isInteger(level) ? level : null,
      order: Number.isInteger(level) ? level : moduleIndex,
      titleFr,
      titleEn,
      descriptionFr: text(m.descriptionFr),
      descriptionEn: text(m.descriptionEn),
      guideMediaId: guide || null,
      lessons: assignParts(lessons),
    });
  });
  return { courses, version, media, errors };
}

export interface ImportReport {
  apply: boolean;
  refused: string[];
  media: { inFile: number; new: number };
  courses: Array<{
    slug: string;
    action: 'create' | 'update';
    parts: number;
    quizQuestions: number;
    /** Leçons sans vidéo dans le fichier (« à venir », non servies). */
    missingVideos: number;
    lessons: { created: number; updated: number; removed: number };
  }>;
}

export async function importCourseManifest(
  prisma: PrismaClient,
  raw: unknown,
  {
    apply,
    allowMissingVideos = false,
  }: { apply: boolean; allowMissingVideos?: boolean },
): Promise<ImportReport> {
  const parsed = parseCourseManifest(raw, { allowMissingVideos });
  const report: ImportReport = {
    apply,
    refused: [...parsed.errors],
    media: { inFile: parsed.media.size, new: 0 },
    courses: [],
  };
  if (report.refused.length) return report;

  const existing = await prisma.academyCourse.findMany({
    where: { slug: { in: parsed.courses.map((c) => c.slug) } },
    include: { lessons: { select: { id: true, slug: true } } },
  });
  const bySlug = new Map(existing.map((c) => [c.slug, c]));

  for (const course of parsed.courses) {
    const current = bySlug.get(course.slug);
    if (current?.status === 'published' && course.lessons.length === 0) {
      report.refused.push(`${course.slug} : cours publié, le manifest n'a aucune leçon`);
    }
  }
  if (report.refused.length) return report;

  const knownMedia = new Set(
    (
      await prisma.academyMedia.findMany({
        where: { id: { in: [...parsed.media.keys()] } },
        select: { id: true },
      })
    ).map((m) => m.id),
  );
  const newMedia = [...parsed.media.entries()].filter(([id]) => !knownMedia.has(id));
  report.media.new = newMedia.length;
  if (apply) {
    for (const [id, { mime, base64 }] of newMedia) {
      const bytes = Buffer.from(base64, 'base64');
      if (createHash('sha256').update(bytes).digest('hex') !== id) {
        report.refused.push(`media ${id.slice(0, 8)}… : empreinte incorrecte`);
        return report;
      }
      await prisma.academyMedia.create({
        data: { id, mime, sizeBytes: bytes.length, bytes },
      });
    }
  }

  for (const course of parsed.courses) {
    const current = bySlug.get(course.slug);
    const currentSlugs = new Set((current?.lessons ?? []).map((l) => l.slug));
    const nextSlugs = new Set(course.lessons.map((l) => l.slug));
    const removed = [...currentSlugs].filter((s) => !nextSlugs.has(s));
    report.courses.push({
      slug: course.slug,
      action: current ? 'update' : 'create',
      parts: new Set(course.lessons.map((l) => l.part?.index)).size,
      quizQuestions: course.lessons.reduce((n, l) => n + l.quiz.length, 0),
      missingVideos: course.lessons.filter((l) => !l.youtubeVideoId).length,
      lessons: {
        created: course.lessons.filter((l) => !currentSlugs.has(l.slug)).length,
        updated: course.lessons.filter((l) => currentSlugs.has(l.slug)).length,
        removed: removed.length,
      },
    });
    if (!apply) continue;

    const fields = {
      track: course.track,
      level: course.level,
      order: course.order,
      titleFr: course.titleFr,
      titleEn: course.titleEn,
      descriptionFr: course.descriptionFr,
      descriptionEn: course.descriptionEn,
      contentVersion: parsed.version,
      guideMediaId: course.guideMediaId,
    };
    await prisma.$transaction(async (tx) => {
      const saved = await tx.academyCourse.upsert({
        where: { slug: course.slug },
        create: {
          slug: course.slug,
          ...fields,
          status: 'draft',
          announced: false,
          access: defaultCourseAccess(course),
        },
        update: fields,
      });
      if (removed.length) {
        await tx.academyLesson.deleteMany({
          where: { courseId: saved.id, slug: { in: removed } },
        });
      }
      for (const lesson of course.lessons) {
        const video = lesson.youtubeVideoId
          ? {
              youtubeVideoId: lesson.youtubeVideoId,
              videoUrl: `https://www.youtube.com/watch?v=${lesson.youtubeVideoId}`,
            }
          : null;
        const data = {
          order: lesson.order,
          type: lesson.type,
          titleFr: lesson.titleFr,
          titleEn: lesson.titleEn,
          durationSeconds: lesson.durationSeconds,
          partIndex: lesson.part?.index ?? 0,
          partTitleFr: lesson.part?.titleFr ?? null,
          partTitleEn: lesson.part?.titleEn ?? null,
          quiz: lesson.quiz.length
            ? (lesson.quiz as unknown as Prisma.InputJsonValue)
            : Prisma.DbNull,
        };
        await tx.academyLesson.upsert({
          where: { courseId_slug: { courseId: saved.id, slug: lesson.slug } },
          create: {
            courseId: saved.id,
            slug: lesson.slug,
            ...data,
            youtubeVideoId: video?.youtubeVideoId ?? null,
            videoUrl: video?.videoUrl ?? '',
          },
          // Une leçon sans vidéo dans le fichier ne retire jamais une vidéo
          // déjà en ligne : le lien existant est gardé.
          update: { ...data, ...(video ?? {}) },
        });
      }
    });
  }
  return report;
}

// ── bundle (sur le Mac) ──────────────────────────────────────────────────────

/** `hsk-1` → `hsk1` : nom du dossier des leçons et des sons d'un module. */
export function moduleDirName(moduleId: string): string {
  return moduleId.replace(/-/g, '');
}

export function buildCourseBundle(
  courseRoot: string,
  encodeAudio: (wavPath: string) => Buffer = encodeWithFfmpeg,
): { bundle: Record<string, unknown>; missingLessonFiles: string[]; audioClips: number } {
  const manifest = record(JSON.parse(readFileSync(join(courseRoot, 'manifest.json'), 'utf8')));
  const media: Record<string, { mime: string; base64: string }> = {};
  const missingLessonFiles: string[] = [];
  const store = (wav: string): string | undefined => {
    if (!existsSync(wav)) return undefined;
    const bytes = encodeAudio(wav);
    const id = createHash('sha256').update(bytes).digest('hex');
    media[id] = { mime: 'audio/mp4', base64: bytes.toString('base64') };
    return id;
  };
  const modules = (Array.isArray(manifest.modules) ? manifest.modules : []).map((rawModule) => {
    const m = record(rawModule);
    const dir = moduleDirName(text(m.id));
    // Guide de l'étudiant (scripts/build_student_guide.py) : out/guide/Guide-HSK1-KPB.pdf
    const guidePath = join(courseRoot, 'out', 'guide', `Guide-${dir.toUpperCase()}-KPB.pdf`);
    let guideMediaId: string | undefined;
    if (existsSync(guidePath)) {
      const bytes = readFileSync(guidePath);
      guideMediaId = createHash('sha256').update(bytes).digest('hex');
      media[guideMediaId] = { mime: 'application/pdf', base64: bytes.toString('base64') };
    }
    const lessons = (Array.isArray(m.lessons) ? m.lessons : []).map((rawLesson) => {
      const l = record(rawLesson);
      const slug = text(l.slug);
      const lessonPath = join(courseRoot, 'lessons', dir, `${slug}.json`);
      let quiz: QuizQuestion[] = [];
      if (existsSync(lessonPath)) {
        const clips = join(courseRoot, 'assets', 'audio', dir, slug, 'clips');
        quiz = quizFromLessonFile(JSON.parse(readFileSync(lessonPath, 'utf8')), (qid) => ({
          slow: store(join(clips, `zh_${qid}_stim1.wav`)),
          natural: store(join(clips, `zh_${qid}_stim2.wav`)),
        }));
      } else {
        missingLessonFiles.push(`${dir}/${slug}`);
      }
      return {
        slug,
        order: l.order,
        titleFr: l.titleFr,
        titleEn: l.titleEn,
        type: l.type,
        durationSeconds: l.durationSeconds,
        youtubeVideoId: l.youtubeVideoId,
        ...(l.part ? { part: l.part } : {}),
        quiz,
      };
    });
    return {
      id: m.id,
      ...(m.track ? { track: m.track } : {}),
      hskLevel: m.hskLevel,
      titleFr: m.titleFr,
      titleEn: m.titleEn,
      descriptionFr: m.descriptionFr,
      descriptionEn: m.descriptionEn,
      ...(guideMediaId ? { guideMediaId } : {}),
      lessons,
    };
  });
  return {
    bundle: {
      schemaVersion: BUNDLE_SCHEMA,
      generatedAt: new Date().toISOString(),
      manifestGeneratedAt: manifest.generatedAt ?? null,
      modules,
      media,
    },
    missingLessonFiles,
    audioClips: Object.values(media).filter((m) => m.mime.startsWith('audio/')).length,
  };
}

/** WAV → AAC mono 48 kb/s (quelques dizaines de Ko par phrase). */
function encodeWithFfmpeg(wavPath: string): Buffer {
  const dir = mkdtempSync(join(tmpdir(), 'kpb-course-audio-'));
  const out = join(dir, 'clip.m4a');
  try {
    execFileSync('ffmpeg', [
      '-v', 'error', '-y', '-i', wavPath,
      '-ac', '1', '-ar', '24000', '-c:a', 'aac', '-b:a', '48k',
      '-map_metadata', '-1', '-fflags', '+bitexact', '-flags:a', '+bitexact',
      out,
    ]);
    return readFileSync(out);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
}

const USAGE = [
  'Usage :',
  '  courses:bundle -- <dossier-du-cours> <sortie.json>',
  '  courses:adapt-english -- <manifest-du-cours-d-anglais.json> <sortie.json>',
  '  courses:import -- <bundle.json | manifest.json> [--apply] [--allow-missing-videos]',
  '      défaut : aperçu ; --allow-missing-videos accepte les leçons sans vidéo',
  '      (comptées « à venir », non montrées aux élèves)',
].join('\n');

async function main(argv = process.argv.slice(2)) {
  const [command, ...rest] = argv;
  if (command === 'bundle') {
    const [courseRoot, out] = rest;
    if (!courseRoot || !out) {
      console.error(USAGE);
      process.exitCode = 2;
      return;
    }
    const { bundle, missingLessonFiles, audioClips } = buildCourseBundle(courseRoot);
    writeFileSync(out, JSON.stringify(bundle));
    console.log(JSON.stringify({ out, audioClips, missingLessonFiles }, null, 2));
    return;
  }
  if (command === 'adapt-english') {
    const [source, out] = rest;
    if (!source || !out) {
      console.error(USAGE);
      process.exitCode = 2;
      return;
    }
    const { manifest, errors, summary } = adaptEnglishManifest(
      JSON.parse(readFileSync(source, 'utf8')),
    );
    if (errors.length) {
      console.error(JSON.stringify({ refused: errors }, null, 2));
      console.error('Conversion refusée : rien n’a été écrit.');
      process.exitCode = 2;
      return;
    }
    writeFileSync(out, JSON.stringify(manifest, null, 2));
    console.log(JSON.stringify({ out, modules: summary }, null, 2));
    return;
  }
  if (command !== 'import') {
    console.error(USAGE);
    process.exitCode = 2;
    return;
  }
  const file = rest.find((a) => !a.startsWith('--'));
  const unknown = rest.filter(
    (a) => a.startsWith('--') && a !== '--apply' && a !== '--allow-missing-videos',
  );
  if (!file || unknown.length) {
    console.error(USAGE);
    process.exitCode = 2;
    return;
  }
  if (!process.env.DATABASE_URL && existsSync('.env')) loadEnvFile('.env');
  const raw: unknown = JSON.parse(readFileSync(file, 'utf8'));
  const prisma = new PrismaClient();
  try {
    const report = await importCourseManifest(prisma, raw, {
      apply: rest.includes('--apply'),
      allowMissingVideos: rest.includes('--allow-missing-videos'),
    });
    console.log(JSON.stringify(report, null, 2));
    if (report.refused.length) {
      console.error('Import refusé : rien n’a été écrit.');
      process.exitCode = 2;
    } else if (!report.apply) {
      console.log('Aperçu seulement : relancer avec --apply pour écrire.');
    }
  } finally {
    await prisma.$disconnect();
  }
}

if (require.main === module) {
  void main().catch((error: unknown) => {
    console.error(
      `courses a échoué : ${error instanceof Error ? error.message : String(error)}`,
    );
    process.exitCode = 1;
  });
}
