import {
  ForbiddenException,
  Injectable,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import type {
  AcademyCourse,
  AcademyCourseAccess,
  AcademyLesson,
  Prisma,
} from '@prisma/client';

import { PrismaService } from '../prisma/prisma.service';
import { GrantCourseAccessDto, UpdateCourseDto } from './dto/course-admin.dto';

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
 *   invisibles.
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

function lessonView(lesson: AcademyLesson) {
  return {
    id: lesson.id,
    slug: lesson.slug,
    type: lesson.type,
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
  const lessonCount = state === 'comingSoon' ? 0 : course.lessons.length;
  const totalDurationSeconds =
    state === 'comingSoon'
      ? 0
      : course.lessons.reduce((sum, l) => sum + l.durationSeconds, 0);
  return {
    id: course.id,
    slug: course.slug,
    track: course.track,
    level: course.level,
    order: course.order,
    access: course.access,
    state,
    title: { fr: course.titleFr, en: course.titleEn },
    description: { fr: course.descriptionFr, en: course.descriptionEn },
    coverImageUrl: course.coverImageUrl,
    lessonCount,
    totalDurationSeconds,
    // Parties « à valider » : seules celles qui ont un quiz comptent (un
    // cours sans quiz, comme le CSCA, n'affiche pas « 0 / 6 validées »).
    partCount:
      state === 'comingSoon'
        ? 0
        : new Set(
            course.lessons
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

  async listForStudent(userId: string, now = new Date()) {
    this.assertDb();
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
    const accessIds =
      course.access === 'granted'
        ? await this.activeAccessCourseIds(userId, now)
        : new Set<string>();
    const state = studentCourseState(course, accessIds.has(course.id));
    return {
      course: courseSummary(course, state),
      lessons: state === 'available' ? course.lessons.map(lessonView) : [],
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
          _count: { select: { accesses: { where: { revokedAt: null } } } },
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
    const now = new Date();
    return {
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
    const email = input.email.trim().toLowerCase();
    const user = await this.prismaService.execute((prisma) =>
      prisma.userProfile.findFirst({
        where: { email: { equals: email, mode: 'insensitive' } },
        select: { id: true, fullName: true, email: true },
      }),
    );
    if (!user) {
      throw new NotFoundException(
        'No student account with this email. The student must sign in to the app first.',
      );
    }
    const expiresAt = input.expiresAt ? new Date(input.expiresAt) : null;
    const access = await this.prismaService.execute((prisma) =>
      prisma.academyCourseAccess.upsert({
        where: { userId_courseId: { userId: user.id, courseId } },
        create: {
          userId: user.id,
          courseId,
          grantedBy,
          reason: input.reason ?? null,
          expiresAt,
        },
        update: {
          grantedBy,
          reason: input.reason ?? null,
          expiresAt,
          revokedAt: null,
        },
      }),
    );
    return { id: access!.id, user, active: true };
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
