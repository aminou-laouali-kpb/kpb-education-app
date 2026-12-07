import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import {
  Prisma,
  type AcademyCourse,
  type AcademyCourseAccess,
  type AcademyLesson,
} from '@prisma/client';

import { PrismaService } from '../prisma/prisma.service';
import { courseTrackInfo, lessonTypeLabel } from './courses.labels';
import {
  CourseAccessWebhookDto,
  GrantCourseAccessDto,
  UpdateCourseDto,
} from './dto/course-admin.dto';

/**
 * Catalogue « Cours » (HSK 1 → 4, puis d'autres cours vidéo).
 *
 * Règles servies à l'app :
 * - seuls les cours publiés ou annoncés (« bientôt ») sont listés ;
 * - un cours `free` est ouvert à tout élève connecté ;
 * - un cours `granted` n'envoie ses leçons (donc ses identifiants YouTube)
 *   qu'aux élèves à qui l'équipe a ouvert l'accès, actif (non révoqué, non
 *   expiré) ;
 * - un brouillon n'est jamais servi, même annoncé : ses leçons restent
 *   invisibles ;
 * - une leçon dont la vidéo n'est pas encore en ligne n'est pas servie : elle
 *   est seulement comptée (`pendingLessonCount`, « N leçons à venir »).
 *
 * Accès : l'équipe l'ouvre depuis l'admin (recherche d'élèves) ou par l'entrée
 * n8n (formulaire). Une adresse sans compte reçoit un accès « en attente »,
 * appliqué dès que l'élève se connecte avec cette adresse.
 *
 * Aucune notion de prix : l'accès réservé n'est jamais vendu dans l'app
 * (Apple 3.1.1).
 */
export type StudentCourseState = 'available' | 'locked' | 'comingSoon';

type CourseWithLessons = AcademyCourse & { lessons: AcademyLesson[] };

export function isAccessActive(
  access: Pick<AcademyCourseAccess, 'revokedAt' | 'expiresAt'> | null | undefined,
  now: Date,
): boolean {
  if (!access) return false;
  if (access.revokedAt) return false;
  if (access.expiresAt && access.expiresAt.getTime() <= now.getTime()) {
    return false;
  }
  return true;
}

export function studentCourseState(
  course: Pick<AcademyCourse, 'status' | 'access'>,
  hasAccess: boolean,
): StudentCourseState {
  if (course.status !== 'published') return 'comingSoon';
  if (course.access === 'free') return 'available';
  return hasAccess ? 'available' : 'locked';
}

/** Une leçon n'est montrée à l'élève que si sa vidéo est en ligne. */
export function lessonHasVideo(
  lesson: Pick<AcademyLesson, 'youtubeVideoId'>,
): boolean {
  return !!lesson.youtubeVideoId && lesson.youtubeVideoId.trim().length > 0;
}

/** Adresse e-mail comparable : sans espaces autour, en minuscules. */
export function normalizeEmail(email: string): string {
  return email.trim().toLowerCase();
}

function lessonView(lesson: AcademyLesson) {
  return {
    id: lesson.id,
    slug: lesson.slug,
    type: lesson.type,
    // Libellé servi : un type que l'app ne connaît pas s'affiche quand même.
    typeLabel: lessonTypeLabel(lesson.type),
    order: lesson.order,
    title: { fr: lesson.titleFr, en: lesson.titleEn },
    videoUrl: lesson.videoUrl,
    youtubeVideoId: lesson.youtubeVideoId,
    durationSeconds: lesson.durationSeconds,
    part: {
      index: lesson.partIndex,
      title: { fr: lesson.partTitleFr ?? '', en: lesson.partTitleEn ?? '' },
    },
    quiz: Array.isArray(lesson.quiz) ? lesson.quiz : [],
  };
}

function courseSummary(
  course: CourseWithLessons,
  state: StudentCourseState,
) {
  const ready = course.lessons.filter(lessonHasVideo);
  const lessonCount = state === 'comingSoon' ? 0 : ready.length;
  const totalDurationSeconds =
    state === 'comingSoon'
      ? 0
      : ready.reduce((sum, l) => sum + l.durationSeconds, 0);
  const trackInfo = courseTrackInfo(course.track);
  return {
    id: course.id,
    slug: course.slug,
    track: course.track,
    // Titre, phrase d'introduction et rang de la famille, servis : une
    // famille que l'app ne connaît pas s'affiche quand même correctement.
    trackTitle: trackInfo?.title ?? null,
    trackIntro: trackInfo?.intro ?? null,
    trackRank: trackInfo?.rank ?? null,
    level: course.level,
    order: course.order,
    access: course.access,
    state,
    title: { fr: course.titleFr, en: course.titleEn },
    description: { fr: course.descriptionFr, en: course.descriptionEn },
    coverImageUrl: course.coverImageUrl,
    lessonCount,
    // Leçons dont la vidéo n'est pas encore en ligne (« N leçons à venir »).
    pendingLessonCount:
      state === 'comingSoon' ? 0 : course.lessons.length - ready.length,
    totalDurationSeconds,
    // Parties « à valider » : seules celles qui ont un quiz comptent (un
    // cours sans quiz, comme le CSCA, n'affiche pas « 0 / 6 validées »).
    partCount:
      state === 'comingSoon'
        ? 0
        : new Set(
            ready
              .filter((l) => Array.isArray(l.quiz) && l.quiz.length > 0)
              .map((l) => l.partIndex),
          ).size,
    // Le guide PDF suit l'accès : un cours réservé ne le donne qu'à qui l'a.
    guideMediaId: state === 'available' ? course.guideMediaId : null,
  };
}

const VISIBLE_TO_STUDENTS: Prisma.AcademyCourseWhereInput = {
  OR: [{ status: 'published' }, { announced: true, status: 'draft' }],
};

@Injectable()
export class CoursesService {
  constructor(private readonly prismaService: PrismaService) {}

  private assertDb() {
    if (!this.prismaService.isEnabled) {
      throw new ServiceUnavailableException(
        'Database is not configured. Set DATABASE_URL.',
      );
    }
  }

  private async activeAccessCourseIds(userId: string, now: Date) {
    const rows = await this.prismaService.execute((prisma) =>
      prisma.academyCourseAccess.findMany({
        where: { userId, revokedAt: null },
      }),
    );
    return new Set(
      (rows ?? []).filter((a) => isAccessActive(a, now)).map((a) => a.courseId),
    );
  }

  /**
   * Transforme en accès réels les accès « en attente » posés sur l'adresse de
   * cet élève (formulaire rempli avant la création du compte). Sans effet le
   * reste du temps : une seule lecture, vide dans le cas courant.
   */
  private async claimPendingAccesses(userId: string) {
    const user = await this.prismaService.execute((prisma) =>
      prisma.userProfile.findUnique({
        where: { id: userId },
        select: { email: true },
      }),
    );
    if (!user?.email) return;
    const email = normalizeEmail(user.email);
    const pending = await this.prismaService.execute((prisma) =>
      prisma.academyCoursePendingAccess.findMany({ where: { email } }),
    );
    if (!pending?.length) return;
    await this.prismaService.execute((prisma) =>
      prisma.$transaction(async (tx) => {
        for (const p of pending) {
          await tx.academyCourseAccess.upsert({
            where: { userId_courseId: { userId, courseId: p.courseId } },
            create: {
              userId,
              courseId: p.courseId,
              grantedBy: p.grantedBy,
              reason: p.reason,
              expiresAt: p.expiresAt,
            },
            update: {
              grantedBy: p.grantedBy,
              reason: p.reason,
              expiresAt: p.expiresAt,
              revokedAt: null,
            },
          });
        }
        await tx.academyCoursePendingAccess.deleteMany({
          where: { id: { in: pending.map((p) => p.id) } },
        });
      }),
    );
  }

  async listForStudent(userId: string, now = new Date()) {
    this.assertDb();
    await this.claimPendingAccesses(userId);
    const [courses, accessIds] = await Promise.all([
      this.prismaService.execute((prisma) =>
        prisma.academyCourse.findMany({
          where: VISIBLE_TO_STUDENTS,
          include: { lessons: true },
          orderBy: [{ track: 'asc' }, { order: 'asc' }],
        }),
      ),
      this.activeAccessCourseIds(userId, now),
    ]);
    return {
      courses: (courses ?? []).map((c) =>
        courseSummary(c, studentCourseState(c, accessIds.has(c.id))),
      ),
    };
  }

  async getForStudent(userId: string, slug: string, now = new Date()) {
    this.assertDb();
    const course = await this.prismaService.execute((prisma) =>
      prisma.academyCourse.findFirst({
        where: { slug, ...VISIBLE_TO_STUDENTS },
        include: { lessons: { orderBy: { order: 'asc' } } },
      }),
    );
    if (!course) throw new NotFoundException('Course not found.');
    if (course.access === 'granted') await this.claimPendingAccesses(userId);
    const accessIds =
      course.access === 'granted'
        ? await this.activeAccessCourseIds(userId, now)
        : new Set<string>();
    const state = studentCourseState(course, accessIds.has(course.id));
    return {
      course: courseSummary(course, state),
      lessons:
        state === 'available'
          ? course.lessons.filter(lessonHasVideo).map(lessonView)
          : [],
    };
  }

  /** Un son de quiz (adressé par son SHA-256). */
  async getMedia(id: string) {
    this.assertDb();
    if (!/^[a-f0-9]{64}$/.test(id)) throw new NotFoundException('Media not found.');
    const media = await this.prismaService.execute((prisma) =>
      prisma.academyMedia.findUnique({ where: { id } }),
    );
    if (!media) throw new NotFoundException('Media not found.');
    return media;
  }

  // ── Admin ────────────────────────────────────────────────────────────────

  async listAdmin() {
    this.assertDb();
    const courses = await this.prismaService.execute((prisma) =>
      prisma.academyCourse.findMany({
        include: {
          lessons: { orderBy: { order: 'asc' } },
          _count: {
            select: {
              accesses: { where: { revokedAt: null } },
              pendingAccesses: true,
            },
          },
        },
        orderBy: [{ track: 'asc' }, { order: 'asc' }],
      }),
    );
    return {
      courses: (courses ?? []).map((c) => ({
        id: c.id,
        slug: c.slug,
        track: c.track,
        level: c.level,
        order: c.order,
        access: c.access,
        status: c.status,
        announced: c.announced,
        titleFr: c.titleFr,
        titleEn: c.titleEn,
        contentVersion: c.contentVersion,
        updatedAt: c.updatedAt.toISOString(),
        activeAccessCount: c._count.accesses,
        pendingAccessCount: c._count.pendingAccesses,
        missingVideoCount: c.lessons.filter((l) => !lessonHasVideo(l)).length,
        lessons: c.lessons.map(lessonView),
      })),
    };
  }

  async updateCourse(id: string, input: UpdateCourseDto) {
    this.assertDb();
    const existing = await this.prismaService.execute((prisma) =>
      prisma.academyCourse.findUnique({ where: { id } }),
    );
    if (!existing) throw new NotFoundException('Course not found.');
    const updated = await this.prismaService.execute((prisma) =>
      prisma.academyCourse.update({
        where: { id },
        data: {
          ...(input.status !== undefined ? { status: input.status } : {}),
          ...(input.announced !== undefined
            ? { announced: input.announced }
            : {}),
          ...(input.access !== undefined ? { access: input.access } : {}),
        },
      }),
    );
    return { id: updated!.id, status: updated!.status, announced: updated!.announced, access: updated!.access };
  }

  async listAccesses(courseId: string) {
    this.assertDb();
    const rows = await this.prismaService.execute((prisma) =>
      prisma.academyCourseAccess.findMany({
        where: { courseId },
        include: { user: { select: { id: true, fullName: true, email: true } } },
        orderBy: { createdAt: 'desc' },
      }),
    );
    const pending = await this.prismaService.execute((prisma) =>
      prisma.academyCoursePendingAccess.findMany({
        where: { courseId },
        orderBy: { createdAt: 'desc' },
      }),
    );
    const now = new Date();
    return {
      pending: (pending ?? []).map((p) => ({
        id: p.id,
        email: p.email,
        grantedBy: p.grantedBy,
        reason: p.reason,
        expiresAt: p.expiresAt?.toISOString() ?? null,
        createdAt: p.createdAt.toISOString(),
      })),
      accesses: (rows ?? []).map((a) => ({
        id: a.id,
        user: a.user,
        grantedBy: a.grantedBy,
        reason: a.reason,
        expiresAt: a.expiresAt?.toISOString() ?? null,
        revokedAt: a.revokedAt?.toISOString() ?? null,
        createdAt: a.createdAt.toISOString(),
        active: isAccessActive(a, now),
      })),
    };
  }

  /**
   * Ouvre un cours réservé à un élève, désigné par son compte (`userId`) ou
   * par son e-mail. Un e-mail sans compte reçoit un accès « en attente »
   * (`pending: true`), appliqué à sa première connexion.
   */
  async grantAccess(
    courseId: string,
    input: GrantCourseAccessDto,
    grantedBy: string,
  ) {
    this.assertDb();
    const course = await this.prismaService.execute((prisma) =>
      prisma.academyCourse.findUnique({ where: { id: courseId } }),
    );
    if (!course) throw new NotFoundException('Course not found.');
    if (course.access !== 'granted') {
      throw new ForbiddenException(
        'This course is free for every signed-in student: no access to grant.',
      );
    }
    const userId = input.userId?.trim();
    const email = input.email ? normalizeEmail(input.email) : '';
    if (!userId && !email) {
      throw new BadRequestException('Provide the student account or an email.');
    }
    const select = { id: true, fullName: true, email: true } as const;
    const user = userId
      ? await this.prismaService.execute((prisma) =>
          prisma.userProfile.findUnique({ where: { id: userId }, select }),
        )
      : await this.prismaService.execute((prisma) =>
          prisma.userProfile.findFirst({
            where: { email: { equals: email, mode: 'insensitive' } },
            select,
          }),
        );
    if (userId && !user) throw new NotFoundException('Student not found.');
    const expiresAt = input.expiresAt ? new Date(input.expiresAt) : null;
    const reason = input.reason ?? null;
    if (!user) {
      const pending = await this.prismaService.execute((prisma) =>
        prisma.academyCoursePendingAccess.upsert({
          where: { email_courseId: { email, courseId } },
          create: { email, courseId, grantedBy, reason, expiresAt },
          update: { grantedBy, reason, expiresAt },
        }),
      );
      return {
        id: pending!.id,
        pending: true as const,
        email,
        user: null,
        active: false,
      };
    }
    const access = await this.prismaService.execute((prisma) =>
      prisma.academyCourseAccess.upsert({
        where: { userId_courseId: { userId: user.id, courseId } },
        create: { userId: user.id, courseId, grantedBy, reason, expiresAt },
        update: { grantedBy, reason, expiresAt, revokedAt: null },
      }),
    );
    return {
      id: access!.id,
      pending: false as const,
      email: user.email,
      user,
      active: true,
    };
  }

  async cancelPendingAccess(pendingId: string) {
    this.assertDb();
    const existing = await this.prismaService.execute((prisma) =>
      prisma.academyCoursePendingAccess.findUnique({ where: { id: pendingId } }),
    );
    if (!existing) throw new NotFoundException('Pending access not found.');
    await this.prismaService.execute((prisma) =>
      prisma.academyCoursePendingAccess.delete({ where: { id: pendingId } }),
    );
    return { id: pendingId, cancelled: true };
  }

  /**
   * Recherche d'élèves pour l'admin : par nom, prénom ou e-mail (chaque mot
   * de la recherche doit se retrouver dans le nom ou dans l'e-mail), avec
   * leurs accès aux cours.
   */
  async searchStudents(query: string, now = new Date()) {
    this.assertDb();
    const words = query
      .trim()
      .split(/\s+/)
      .filter((w) => w.length > 0)
      .slice(0, 5);
    if (words.join('').length < 2) return { students: [] };
    const where: Prisma.UserProfileWhereInput = {
      AND: words.map((w) => ({
        OR: [
          { fullName: { contains: w, mode: Prisma.QueryMode.insensitive } },
          { email: { contains: w, mode: Prisma.QueryMode.insensitive } },
        ],
      })),
    };
    const users = await this.prismaService.execute((prisma) =>
      prisma.userProfile.findMany({
        where,
        select: {
          id: true,
          fullName: true,
          email: true,
          countryOfResidence: true,
          createdAt: true,
          courseAccesses: {
            select: {
              id: true,
              courseId: true,
              expiresAt: true,
              revokedAt: true,
              grantedBy: true,
              createdAt: true,
            },
          },
        },
        orderBy: [{ fullName: 'asc' }, { email: 'asc' }],
        take: 25,
      }),
    );
    return {
      students: (users ?? []).map((u) => ({
        id: u.id,
        fullName: u.fullName,
        email: u.email,
        country: u.countryOfResidence,
        createdAt: u.createdAt.toISOString(),
        accesses: u.courseAccesses.map((a) => ({
          id: a.id,
          courseId: a.courseId,
          grantedBy: a.grantedBy,
          expiresAt: a.expiresAt?.toISOString() ?? null,
          active: isAccessActive(a, now),
        })),
      })),
    };
  }

  /**
   * Entrée n8n (formulaire Google → webhook) : ouvre ou retire des cours
   * réservés à une adresse e-mail. Une ligne de résultat par cours demandé ;
   * rien n'est écrit si un slug est inconnu.
   */
  async applyAccessWebhook(input: CourseAccessWebhookDto, source: string) {
    this.assertDb();
    const email = normalizeEmail(input.email);
    const slugs = [...new Set(input.courses.map((c) => c.trim().toLowerCase()))];
    const courses = await this.prismaService.execute((prisma) =>
      prisma.academyCourse.findMany({
        where: { slug: { in: slugs } },
        select: { id: true, slug: true, access: true },
      }),
    );
    const bySlug = new Map((courses ?? []).map((c) => [c.slug, c]));
    const unknown = slugs.filter((s) => !bySlug.has(s));
    if (unknown.length) {
      throw new BadRequestException({
        message: 'Unknown course.',
        code: 'unknown_course',
        unknown,
      });
    }
    const revoke = input.action === 'revoke';
    const results: Array<{ course: string; status: string }> = [];
    let accountFound = false;
    for (const slug of slugs) {
      const course = bySlug.get(slug)!;
      if (revoke) {
        const done = await this.revokeByEmail(course.id, email);
        accountFound = accountFound || done.accountFound;
        results.push({ course: slug, status: done.changed ? 'revoked' : 'nothing_to_revoke' });
        continue;
      }
      if (course.access !== 'granted') {
        results.push({ course: slug, status: 'already_free' });
        continue;
      }
      const granted = await this.grantAccess(
        course.id,
        { email, reason: input.reason, expiresAt: input.expiresAt },
        source,
      );
      accountFound = accountFound || !granted.pending;
      results.push({ course: slug, status: granted.pending ? 'pending' : 'granted' });
    }
    return { email, accountFound, results };
  }

  private async revokeByEmail(courseId: string, email: string) {
    const user = await this.prismaService.execute((prisma) =>
      prisma.userProfile.findFirst({
        where: { email: { equals: email, mode: 'insensitive' } },
        select: { id: true },
      }),
    );
    const pending = await this.prismaService.execute((prisma) =>
      prisma.academyCoursePendingAccess.deleteMany({ where: { email, courseId } }),
    );
    let revoked = 0;
    if (user) {
      const updated = await this.prismaService.execute((prisma) =>
        prisma.academyCourseAccess.updateMany({
          where: { userId: user.id, courseId, revokedAt: null },
          data: { revokedAt: new Date() },
        }),
      );
      revoked = updated?.count ?? 0;
    }
    return { accountFound: !!user, changed: revoked + (pending?.count ?? 0) > 0 };
  }

  async revokeAccess(accessId: string) {
    this.assertDb();
    const existing = await this.prismaService.execute((prisma) =>
      prisma.academyCourseAccess.findUnique({ where: { id: accessId } }),
    );
    if (!existing) throw new NotFoundException('Access not found.');
    await this.prismaService.execute((prisma) =>
      prisma.academyCourseAccess.update({
        where: { id: accessId },
        data: { revokedAt: existing.revokedAt ?? new Date() },
      }),
    );
    return { id: accessId, active: false };
  }
}
