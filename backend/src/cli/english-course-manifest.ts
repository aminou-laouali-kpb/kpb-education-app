/**
 * Cours d'anglais → format lu par `courses:import`.
 *
 * Le dossier du cours d'anglais tient son propre manifest (schéma de
 * production : `youtubeUrl`, `requiresPass`, `isFreePreview`, `file`, pas de
 * slug de leçon). Cette conversion est PURE : elle ne lit ni n'écrit rien, et
 * refuse plutôt que de deviner.
 *
 * Règles :
 * - module → cours de la famille `english`, niveau = `displayOrder` (1 à 6).
 *   C'est ce niveau qui décide de l'accès à la création : 1 et 2 ouverts à
 *   tous, les suivants réservés (`defaultCourseAccess`). `requiresPass` et
 *   `isFreePreview` ne sont PAS repris : l'accès se règle par cours, dans
 *   l'admin, et l'app ne parle jamais de prix.
 * - slug de leçon = nom du fichier vidéo sans extension (`01-se-presenter`) ;
 *   sans fichier, `lecon-NN`.
 * - `youtubeUrl` → identifiant de 11 caractères. Vide = leçon « à venir »
 *   (l'import la garde hors de vue des élèves avec `--allow-missing-videos`).
 *   Une adresse présente mais illisible est une ERREUR, pas une leçon à venir.
 * - parties : une partie se termine par une leçon de type `review` (les
 *   révisions cumulatives). Un module sans révision forme une seule partie.
 */

const YOUTUBE_ID = /^[\w-]{11}$/;

export interface EnglishAdaptResult {
  manifest: { generatedAt: string; modules: Array<Record<string, unknown>> };
  errors: string[];
  summary: Array<{
    slug: string;
    level: number;
    lessons: number;
    withVideo: number;
    parts: number;
  }>;
}

function record(value: unknown): Record<string, unknown> {
  return value && typeof value === 'object' && !Array.isArray(value)
    ? (value as Record<string, unknown>)
    : {};
}

function text(value: unknown): string {
  return typeof value === 'string' ? value.trim() : '';
}

/** Identifiant YouTube d'une adresse (ou d'un identifiant nu) ; `null` si illisible. */
export function youtubeIdFromUrl(raw: string): string | null {
  const value = raw.trim();
  if (YOUTUBE_ID.test(value)) return value;
  let url: URL;
  try {
    url = new URL(value);
  } catch {
    return null;
  }
  const host = url.hostname.replace(/^(www|m)\./, '');
  let id: string | null = null;
  if (host === 'youtu.be') {
    id = url.pathname.split('/')[1] ?? null;
  } else if (host === 'youtube.com' || host === 'youtube-nocookie.com') {
    if (url.pathname === '/watch') id = url.searchParams.get('v');
    else {
      const [, kind, rest] = url.pathname.split('/');
      if (kind === 'embed' || kind === 'shorts' || kind === 'live') id = rest ?? null;
    }
  }
  return id && YOUTUBE_ID.test(id) ? id : null;
}

function lessonSlug(file: string, order: number): string {
  const base = file.split('/').pop()?.replace(/\.[a-z0-9]+$/i, '') ?? '';
  const clean = base
    .toLowerCase()
    .normalize('NFD')
    .replace(/[̀-ͯ]/g, '')
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '');
  return clean || `lecon-${String(order).padStart(2, '0')}`;
}

export function adaptEnglishManifest(
  raw: unknown,
  generatedAt: string = new Date().toISOString(),
): EnglishAdaptResult {
  const errors: string[] = [];
  const summary: EnglishAdaptResult['summary'] = [];
  const modulesRaw = record(raw).modules;
  if (!Array.isArray(modulesRaw) || modulesRaw.length === 0) {
    return {
      manifest: { generatedAt, modules: [] },
      errors: ['manifest : « modules » absent ou vide'],
      summary,
    };
  }
  const levels = new Set<number>();
  const modules = modulesRaw.map((rawModule, index) => {
    const m = record(rawModule);
    const slug = text(m.id);
    const where = `module ${slug || `#${index}`}`;
    const level = Number(m.displayOrder);
    if (!Number.isInteger(level) || level < 1) {
      errors.push(`${where} : displayOrder invalide`);
    } else if (levels.has(level)) {
      errors.push(`${where} : displayOrder ${level} en double`);
    }
    levels.add(level);

    const lessonsRaw = Array.isArray(m.lessons) ? m.lessons : [];
    if (lessonsRaw.length === 0) errors.push(`${where} : aucune leçon`);
    const sorted = lessonsRaw
      .map((l) => record(l))
      .sort((a, b) => Number(a.order) - Number(b.order));
    const seen = new Set<string>();
    let partIndex = 1;
    let withVideo = 0;
    const lessons = sorted.map((l) => {
      const order = Number(l.order);
      let slugL = lessonSlug(text(l.file), order);
      if (seen.has(slugL)) {
        errors.push(`${where} / leçon ${slugL} : slug en double`);
        slugL = `${slugL}-${order}`;
      }
      seen.add(slugL);
      const url = text(l.youtubeUrl);
      const youtubeVideoId = url ? youtubeIdFromUrl(url) : null;
      if (url && !youtubeVideoId) {
        errors.push(`${where} / leçon ${slugL} : adresse YouTube illisible`);
      }
      if (youtubeVideoId) withVideo += 1;
      const type = text(l.type) || 'lesson';
      const lesson = {
        slug: slugL,
        order,
        titleFr: text(l.titleFr),
        titleEn: text(l.titleEn),
        type,
        durationSeconds: Number(l.durationSeconds),
        youtubeVideoId,
        partIndex,
      };
      if (type === 'review') partIndex += 1;
      return lesson;
    });
    const partCount = lessons.length
      ? lessons[lessons.length - 1].partIndex
      : 0;
    summary.push({
      slug,
      level,
      lessons: lessons.length,
      withVideo,
      parts: partCount,
    });
    return {
      id: slug,
      track: 'english',
      level,
      titleFr: text(m.titleFr),
      titleEn: text(m.titleEn),
      descriptionFr: text(m.descriptionFr),
      descriptionEn: text(m.descriptionEn),
      lessons: lessons.map(({ partIndex: p, ...rest }) => ({
        ...rest,
        part:
          partCount > 1
            ? { index: p, titleFr: `Partie ${p}`, titleEn: `Part ${p}` }
            : { index: 1, titleFr: 'Leçons', titleEn: 'Lessons' },
      })),
    };
  });
  return { manifest: { generatedAt, modules }, errors, summary };
}
