import { existsSync, readFileSync } from 'node:fs';
import { loadEnvFile } from 'node:process';

import { PrismaClient } from '@prisma/client';

/**
 * `courses:import` — charge le manifest du dépôt de production vidéo (cours
 * HSK, schéma 2.0.0) dans le catalogue « Cours ».
 *
 *   npm run courses:import -- <manifest.json>            (aperçu, rien n'est écrit)
 *   npm run courses:import -- <manifest.json> --apply
 *
 * Règles :
 * - tout est vérifié AVANT la première écriture : une leçon invalide (sans
 *   identifiant YouTube, titre vide, durée nulle, slug en double) fait
 *   refuser l'import entier ;
 * - un cours nouveau arrive en BROUILLON, invisible des élèves ; son accès par
 *   défaut est `free` pour le niveau 1, `granted` (réservé) au-delà ;
 * - un cours existant garde son statut, son « bientôt » et son accès : ce sont
 *   des décisions prises dans l'admin, qu'un import ne défait pas ;
 * - les leçons sont mises à jour par slug ; celles qui ont disparu du manifest
 *   sont supprimées ;
 * - un cours PUBLIÉ ne peut pas se retrouver sans leçon.
 */

const YOUTUBE_ID = /^[A-Za-z0-9_-]{11}$/;

export interface ManifestLesson {
  slug: string;
  order: number;
  titleFr: string;
  titleEn: string;
  type: string;
  durationSeconds: number;
  youtubeVideoId: string;
  youtubeUrl?: string;
}

export interface ManifestCourse {
  slug: string;
  level: number | null;
  order: number;
  titleFr: string;
  titleEn: string;
  descriptionFr: string;
  descriptionEn: string;
  lessons: ManifestLesson[];
}

function text(value: unknown): string {
  return typeof value === 'string' ? value.trim() : '';
}

/** Lit et valide le manifest ; renvoie les cours ou la liste des erreurs. */
export function parseCourseManifest(raw: unknown): {
  courses: ManifestCourse[];
  version: string | null;
  errors: string[];
} {
  const errors: string[] = [];
  const root = (raw ?? {}) as Record<string, unknown>;
  const modules = Array.isArray(root.modules) ? root.modules : null;
  if (!modules) return { courses: [], version: null, errors: ['manifest : « modules » absent'] };
  const version = text(root.generatedAt) || text(root.schemaVersion) || null;
  const courses: ManifestCourse[] = [];
  const courseSlugs = new Set<string>();

  modules.forEach((m: Record<string, unknown>, moduleIndex: number) => {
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
    lessonsRaw.forEach((l: Record<string, unknown>) => {
      const lslug = text(l.slug);
      const lw = `${where} / leçon ${lslug || '?'}`;
      if (!lslug) errors.push(`${lw} : slug vide`);
      if (lessonSlugs.has(lslug)) errors.push(`${lw} : slug en double`);
      lessonSlugs.add(lslug);
      const youtubeVideoId = text(l.youtubeVideoId);
      if (!YOUTUBE_ID.test(youtubeVideoId)) errors.push(`${lw} : youtubeVideoId absent ou invalide`);
      const order = Number(l.order);
      if (!Number.isInteger(order) || order < 0) errors.push(`${lw} : ordre invalide`);
      const durationSeconds = Math.round(Number(l.durationSeconds));
      if (!Number.isFinite(durationSeconds) || durationSeconds <= 0) {
        errors.push(`${lw} : durée invalide`);
      }
      const ltitleFr = text(l.titleFr);
      const ltitleEn = text(l.titleEn);
      if (!ltitleFr || !ltitleEn) errors.push(`${lw} : titre FR ou EN vide`);
      lessons.push({
        slug: lslug,
        order,
        titleFr: ltitleFr,
        titleEn: ltitleEn,
        type: text(l.type) || 'lesson',
        durationSeconds,
        youtubeVideoId,
        youtubeUrl: text(l.youtubeUrl) || undefined,
      });
    });
    const level = Number(m.hskLevel);
    courses.push({
      slug,
      level: Number.isInteger(level) ? level : null,
      order: Number.isInteger(level) ? level : moduleIndex,
      titleFr,
      titleEn,
      descriptionFr: text(m.descriptionFr),
      descriptionEn: text(m.descriptionEn),
      lessons: lessons.sort((a, b) => a.order - b.order),
    });
  });
  return { courses, version, errors };
}

export interface ImportReport {
  apply: boolean;
  refused: string[];
  courses: Array<{
    slug: string;
    action: 'create' | 'update';
    lessons: { created: number; updated: number; removed: number };
  }>;
}

export async function importCourseManifest(
  prisma: PrismaClient,
  raw: unknown,
  { apply }: { apply: boolean },
): Promise<ImportReport> {
  const parsed = parseCourseManifest(raw);
  const report: ImportReport = { apply, refused: [...parsed.errors], courses: [] };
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

  for (const course of parsed.courses) {
    const current = bySlug.get(course.slug);
    const currentSlugs = new Set((current?.lessons ?? []).map((l) => l.slug));
    const nextSlugs = new Set(course.lessons.map((l) => l.slug));
    const removed = [...currentSlugs].filter((s) => !nextSlugs.has(s));
    report.courses.push({
      slug: course.slug,
      action: current ? 'update' : 'create',
      lessons: {
        created: course.lessons.filter((l) => !currentSlugs.has(l.slug)).length,
        updated: course.lessons.filter((l) => currentSlugs.has(l.slug)).length,
        removed: removed.length,
      },
    });
    if (!apply) continue;

    const fields = {
      track: 'hsk',
      level: course.level,
      order: course.order,
      titleFr: course.titleFr,
      titleEn: course.titleEn,
      descriptionFr: course.descriptionFr,
      descriptionEn: course.descriptionEn,
      contentVersion: parsed.version,
    };
    await prisma.$transaction(async (tx) => {
      const saved = await tx.academyCourse.upsert({
        where: { slug: course.slug },
        create: {
          slug: course.slug,
          ...fields,
          status: 'draft',
          announced: false,
          access: (course.level ?? 1) <= 1 ? 'free' : 'granted',
        },
        update: fields,
      });
      if (removed.length) {
        await tx.academyLesson.deleteMany({
          where: { courseId: saved.id, slug: { in: removed } },
        });
      }
      for (const lesson of course.lessons) {
        const data = {
          order: lesson.order,
          type: lesson.type,
          titleFr: lesson.titleFr,
          titleEn: lesson.titleEn,
          durationSeconds: lesson.durationSeconds,
          youtubeVideoId: lesson.youtubeVideoId,
          videoUrl: `https://www.youtube.com/watch?v=${lesson.youtubeVideoId}`,
        };
        await tx.academyLesson.upsert({
          where: { courseId_slug: { courseId: saved.id, slug: lesson.slug } },
          create: { courseId: saved.id, slug: lesson.slug, ...data },
          update: data,
        });
      }
    });
  }
  return report;
}

const USAGE = 'Usage: courses:import -- <manifest.json> [--apply]  (défaut : aperçu)';

async function main(argv = process.argv.slice(2)) {
  const file = argv.find((a) => !a.startsWith('--'));
  const unknown = argv.filter((a) => a.startsWith('--') && a !== '--apply');
  if (!file || unknown.length) {
    console.error(USAGE);
    process.exitCode = 2;
    return;
  }
  if (!process.env.DATABASE_URL && existsSync('.env')) loadEnvFile('.env');
  const raw: unknown = JSON.parse(readFileSync(file, 'utf8'));
  const prisma = new PrismaClient();
  try {
    const report = await importCourseManifest(prisma, raw, { apply: argv.includes('--apply') });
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
      `courses:import a échoué : ${error instanceof Error ? error.message : String(error)}`,
    );
    process.exitCode = 1;
  });
}
