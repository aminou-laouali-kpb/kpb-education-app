import { createHash, randomUUID } from 'node:crypto';

import { AccountType, PrismaClient } from '@prisma/client';

import { importCourseManifest } from '../../cli/course-manifest.cli';
import type { PrismaService } from '../prisma/prisma.service';
import { CoursesService } from './courses.service';

/**
 * Le catalogue « Cours » contre un vrai PostgreSQL : import du manifest,
 * brouillon jamais servi, cours gratuit, cours réservé (sans accès, avec
 * accès, accès expiré, accès révoqué), réimport qui ne défait pas les
 * décisions de l'admin.
 */
const describePostgres =
  process.env.KPB_RUN_POSTGRES_INTEGRATION === 'true' ? describe : describe.skip;

describePostgres('Catalogue « Cours » — intégration PostgreSQL', () => {
  jest.setTimeout(60_000);

  const prisma = new PrismaClient();
  const prismaService = {
    isEnabled: true,
    execute: <T>(op: (c: PrismaClient) => Promise<T>) => op(prisma),
  } as unknown as PrismaService;
  const service = new CoursesService(prismaService);
  const suffix = randomUUID().slice(0, 8);
  const slug1 = `t-hsk-1-${suffix}`;
  const slug2 = `t-hsk-2-${suffix}`;
  let studentId = '';

  function lesson(n: number) {
    return {
      slug: `l${n}`,
      order: n,
      titleFr: `Leçon ${n}`,
      titleEn: `Lesson ${n}`,
      type: 'vocab',
      durationSeconds: 100 + n,
      youtubeVideoId: `abcdefghij${n}`,
    };
  }
  type L = ReturnType<typeof lesson> & Record<string, unknown>;
  function manifest(lessons1: L[] = [lesson(0), lesson(1)], lessons2: L[] = [lesson(0)]) {
    return {
      schemaVersion: '2.0.0',
      generatedAt: '2026-11-28T00:00:00Z',
      modules: [
        { id: slug1, hskLevel: 1, titleFr: 'HSK 1', titleEn: 'HSK 1', descriptionFr: 'd', descriptionEn: 'd', lessons: lessons1 },
        { id: slug2, hskLevel: 2, titleFr: 'HSK 2', titleEn: 'HSK 2', descriptionFr: 'd', descriptionEn: 'd', lessons: lessons2 },
      ],
    };
  }
  const mine = async () =>
    (await service.listForStudent(studentId)).courses.filter((c) =>
      [slug1, slug2].includes(c.slug),
    );
  const course = (slug: string) =>
    prisma.academyCourse.findUniqueOrThrow({ where: { slug } });

  beforeAll(async () => {
    const user = await prisma.userProfile.create({
      data: {
        accountType: AccountType.student,
        preferredLanguage: 'fr',
        fullName: 'Élève test cours',
        email: `cours-${suffix}@example.test`,
        phone: '',
        countryOfResidence: 'SN',
      } as never,
    });
    studentId = user.id;
  });

  afterAll(async () => {
    await prisma.academyCourse.deleteMany({ where: { slug: { in: [slug1, slug2] } } });
    await prisma.userProfile.deleteMany({ where: { id: studentId } });
    await prisma.$disconnect();
  });

  it("l'aperçu n'écrit rien ; un manifest invalide est refusé en bloc", async () => {
    const preview = await importCourseManifest(prisma, manifest(), { apply: false });
    expect(preview.refused).toEqual([]);
    expect(await prisma.academyCourse.count({ where: { slug: slug1 } })).toBe(0);

    const bad = manifest([lesson(0), { ...lesson(1), youtubeVideoId: '' }]);
    const refused = await importCourseManifest(prisma, bad, { apply: true });
    expect(refused.refused.join()).toMatch(/youtubeVideoId/);
    expect(await prisma.academyCourse.count({ where: { slug: { in: [slug1, slug2] } } })).toBe(0);
  });

  it('un cours importé arrive en brouillon, invisible ; niveau 1 gratuit, niveau 2 réservé', async () => {
    const report = await importCourseManifest(prisma, manifest(), { apply: true });
    expect(report.refused).toEqual([]);
    expect((await course(slug1)).status).toBe('draft');
    expect((await course(slug1)).access).toBe('free');
    expect((await course(slug2)).access).toBe('granted');
    expect(await mine()).toEqual([]);
    await expect(service.getForStudent(studentId, slug1)).rejects.toThrow('Course not found');
  });

  it('« bientôt » : listé sans leçons, détail sans leçons', async () => {
    await service.updateCourse((await course(slug2)).id, { announced: true });
    const [c2] = await mine();
    expect(c2).toMatchObject({ slug: slug2, state: 'comingSoon', lessonCount: 0 });
    const detail = await service.getForStudent(studentId, slug2);
    expect(detail.lessons).toEqual([]);
  });

  it('publié et gratuit : ouvert à tout élève connecté, leçons dans l’ordre', async () => {
    await service.updateCourse((await course(slug1)).id, { status: 'published' });
    const detail = await service.getForStudent(studentId, slug1);
    expect(detail.course.state).toBe('available');
    expect(detail.lessons.map((l) => l.slug)).toEqual(['l0', 'l1']);
    expect(detail.lessons[0].youtubeVideoId).toBe('abcdefghij0');
  });

  it('publié et réservé : verrouillé sans accès, ouvert avec, refermé si expiré ou révoqué', async () => {
    const c2 = await course(slug2);
    await service.updateCourse(c2.id, { status: 'published' });
    let detail = await service.getForStudent(studentId, slug2);
    expect(detail.course.state).toBe('locked');
    expect(detail.lessons).toEqual([]);

    const granted = await service.grantAccess(
      c2.id,
      { email: `COURS-${suffix}@example.test`, reason: 'candidat CSC' },
      'admin@test',
    );
    detail = await service.getForStudent(studentId, slug2);
    expect(detail.course.state).toBe('available');
    expect(detail.lessons).toHaveLength(1);

    await prisma.academyCourseAccess.update({
      where: { id: granted.id },
      data: { expiresAt: new Date(Date.now() - 1000) },
    });
    expect((await service.getForStudent(studentId, slug2)).course.state).toBe('locked');

    await service.grantAccess(c2.id, { email: `cours-${suffix}@example.test` }, 'admin@test');
    expect((await service.getForStudent(studentId, slug2)).course.state).toBe('available');
    await service.revokeAccess(granted.id);
    expect((await service.getForStudent(studentId, slug2)).course.state).toBe('locked');
  });

  it('bundle : parties et quiz servis, quiz caché sans accès, son relu à l’identique', async () => {
    const sound = Buffer.from(`son-${suffix}`);
    const sha = createHash('sha256').update(sound).digest('hex');
    const quiz = [
      {
        id: 'q1',
        mode: 'audio-only',
        promptFr: 'Quel ton ?',
        hidePinyin: true,
        chinese: { hanzi: '买', pinyin: 'mǎi' },
        audio: { slow: sha },
        choices: [
          { id: 'A', labelFr: '1er ton' },
          { id: 'B', labelFr: '3e ton' },
        ],
        correctChoiceId: 'B',
        explanationFr: '买 est au 3e ton.',
      },
    ];
    const bundle = {
      ...manifest(
        [{ ...lesson(1), quiz }, { ...lesson(2), type: 'dialogue', titleFr: 'Dialogue : Au marché', quiz }],
        [{ ...lesson(0), quiz }],
      ),
      schemaVersion: 'kpb-course-bundle/1',
      media: { [sha]: { mime: 'audio/mp4', base64: sound.toString('base64') } },
    };
    const report = await importCourseManifest(prisma, bundle, { apply: true });
    expect(report.refused).toEqual([]);
    expect(report.courses[0]).toMatchObject({ parts: 1, quizQuestions: 2 });

    const detail = await service.getForStudent(studentId, slug1);
    expect(detail.course.partCount).toBe(1);
    expect(detail.lessons[1].part).toEqual({ index: 1, title: { fr: 'Au marché', en: 'Lesson 2' } });
    expect(detail.lessons[0].quiz).toEqual(quiz);

    const locked = await service.getForStudent(studentId, slug2);
    expect(locked.course.state).toBe('locked');
    expect(locked.lessons).toEqual([]);

    const media = await service.getMedia(sha);
    expect(Buffer.from(media.bytes).equals(sound)).toBe(true);
    await prisma.academyMedia.delete({ where: { id: sha } });
  });

  it("donner l'accès à un cours gratuit, ou à un compte qui n'existe pas, est refusé", async () => {
    await expect(
      service.grantAccess((await course(slug1)).id, { email: `cours-${suffix}@example.test` }, 'a'),
    ).rejects.toThrow(/free/);
    await expect(
      service.grantAccess((await course(slug2)).id, { userId: `absent-${suffix}` }, 'a'),
    ).rejects.toThrow(/Student not found/);
    await expect(service.grantAccess((await course(slug2)).id, {}, 'a')).rejects.toThrow(
      /account or an email/,
    );
  });

  it("recherche d'élèves par prénom, nom ou e-mail ; accès donné puis retiré par compte", async () => {
    const c2 = await course(slug2);
    const byName = await service.searchStudents(`test élève`);
    expect(byName.students.map((s) => s.id)).toContain(studentId);
    const byEmail = await service.searchStudents(`COURS-${suffix}`);
    expect(byEmail.students).toHaveLength(1);
    expect(byEmail.students[0]).toMatchObject({ id: studentId, fullName: 'Élève test cours' });
    expect((await service.searchStudents(`introuvable-${suffix}`)).students).toEqual([]);
    expect((await service.searchStudents(' a ')).students).toEqual([]);

    const granted = await service.grantAccess(c2.id, { userId: studentId }, 'admin@test');
    expect(granted).toMatchObject({ pending: false, active: true });
    const [found] = (await service.searchStudents(`cours-${suffix}`)).students;
    expect(found.accesses).toEqual([
      expect.objectContaining({ id: granted.id, courseId: c2.id, active: true }),
    ]);
    await service.revokeAccess(granted.id);
    const [after] = (await service.searchStudents(`cours-${suffix}`)).students;
    expect(after.accesses[0].active).toBe(false);
  });

  it("e-mail sans compte : accès en attente, appliqué dès que l'élève ouvre les cours", async () => {
    const c2 = await course(slug2);
    const lateEmail = `Plus-Tard-${suffix}@example.test`;
    const pending = await service.grantAccess(c2.id, { email: lateEmail, reason: 'formulaire' }, 'admin@test');
    expect(pending).toMatchObject({ pending: true, user: null, active: false });
    // Deux demandes pour la même adresse : une seule ligne en attente.
    await service.grantAccess(c2.id, { email: lateEmail.toLowerCase() }, 'admin@test');
    const listed = await service.listAccesses(c2.id);
    expect(listed.pending.map((p) => p.email)).toEqual([lateEmail.toLowerCase()]);

    const late = await prisma.userProfile.create({
      data: {
        accountType: AccountType.student,
        preferredLanguage: 'fr',
        fullName: 'Arrivé plus tard',
        email: lateEmail,
        phone: '',
        countryOfResidence: 'NE',
      } as never,
    });
    try {
      const list = await service.listForStudent(late.id);
      expect(list.courses.find((c) => c.slug === slug2)?.state).toBe('available');
      expect((await service.listAccesses(c2.id)).pending).toEqual([]);
      expect(
        await prisma.academyCourseAccess.count({ where: { userId: late.id, courseId: c2.id } }),
      ).toBe(1);
    } finally {
      await prisma.userProfile.delete({ where: { id: late.id } });
    }

    const again = await service.grantAccess(c2.id, { email: `jamais-${suffix}@example.test` }, 'a');
    await service.cancelPendingAccess(again.id);
    expect((await service.listAccesses(c2.id)).pending).toEqual([]);
  });

  it('entrée n8n : ouvre, met en attente, retire ; un cours inconnu refuse tout', async () => {
    const email = `cours-${suffix}@example.test`;
    await expect(
      service.applyAccessWebhook({ email, courses: [slug2, `inconnu-${suffix}`] }, 'webhook:n8n'),
    ).rejects.toThrow(/Unknown course/);
    expect((await service.getForStudent(studentId, slug2)).course.state).toBe('locked');

    const granted = await service.applyAccessWebhook(
      { email: email.toUpperCase(), courses: [slug1, slug2] },
      'webhook:n8n',
    );
    expect(granted).toEqual({
      email,
      accountFound: true,
      results: [
        { course: slug1, status: 'already_free' },
        { course: slug2, status: 'granted' },
      ],
    });
    expect((await service.getForStudent(studentId, slug2)).course.state).toBe('available');
    const row = await prisma.academyCourseAccess.findFirstOrThrow({
      where: { userId: studentId, courseId: (await course(slug2)).id },
    });
    expect(row.grantedBy).toBe('webhook:n8n');

    const unknownEmail = `formulaire-${suffix}@example.test`;
    const waiting = await service.applyAccessWebhook({ email: unknownEmail, courses: [slug2] }, 'webhook:n8n');
    expect(waiting).toMatchObject({ accountFound: false, results: [{ course: slug2, status: 'pending' }] });

    const revoked = await service.applyAccessWebhook(
      { email, courses: [slug2], action: 'revoke' },
      'webhook:n8n',
    );
    expect(revoked.results).toEqual([{ course: slug2, status: 'revoked' }]);
    expect((await service.getForStudent(studentId, slug2)).course.state).toBe('locked');
    const cleared = await service.applyAccessWebhook(
      { email: unknownEmail, courses: [slug2], action: 'revoke' },
      'webhook:n8n',
    );
    expect(cleared.results).toEqual([{ course: slug2, status: 'revoked' }]);
    expect(
      (await service.applyAccessWebhook({ email: unknownEmail, courses: [slug2], action: 'revoke' }, 'w'))
        .results,
    ).toEqual([{ course: slug2, status: 'nothing_to_revoke' }]);
  });

  it('leçon sans vidéo : refusée sans option ; avec, comptée « à venir » et jamais servie', async () => {
    const noVideo = { ...lesson(9), youtubeVideoId: '' };
    const refused = await importCourseManifest(prisma, manifest([lesson(1), noVideo]), { apply: true });
    expect(refused.refused.join()).toMatch(/youtubeVideoId/);

    const report = await importCourseManifest(prisma, manifest([lesson(1), lesson(2), noVideo]), {
      apply: true,
      allowMissingVideos: true,
    });
    expect(report.refused).toEqual([]);
    expect(report.courses[0].missingVideos).toBe(1);
    const detail = await service.getForStudent(studentId, slug1);
    expect(detail.lessons.map((l) => l.slug)).toEqual(['l1', 'l2']);
    expect(detail.course).toMatchObject({ lessonCount: 2, pendingLessonCount: 1 });
    expect(detail.course.trackTitle).toEqual({ fr: 'Chinois · HSK', en: 'Chinese · HSK' });
    expect(detail.lessons[0].typeLabel).toEqual({ fr: 'Vocabulaire', en: 'Vocabulary' });
    const admin = (await service.listAdmin()).courses.find((c) => c.slug === slug1);
    expect(admin).toMatchObject({ missingVideoCount: 1 });

    // Le lien arrive : la leçon apparaît. Un fichier qui l'oublie ensuite ne
    // retire pas la vidéo déjà en ligne.
    await importCourseManifest(prisma, manifest([lesson(1), lesson(2), lesson(9)]), { apply: true });
    expect((await service.getForStudent(studentId, slug1)).lessons).toHaveLength(3);
    await importCourseManifest(prisma, manifest([lesson(1), lesson(2), noVideo]), {
      apply: true,
      allowMissingVideos: true,
    });
    const kept = await service.getForStudent(studentId, slug1);
    expect(kept.lessons.map((l) => l.youtubeVideoId)).toEqual([
      'abcdefghij1', 'abcdefghij2', 'abcdefghij9',
    ]);
    await importCourseManifest(prisma, manifest([lesson(1), lesson(2)]), { apply: true });
  });

  it("un réimport met à jour les leçons sans défaire statut ni accès ; publié vide refusé", async () => {
    const report = await importCourseManifest(
      prisma,
      manifest([lesson(2), lesson(3)], [lesson(0)]),
      { apply: true },
    );
    expect(report.courses[0].lessons).toEqual({ created: 1, updated: 1, removed: 1 });
    expect((await course(slug1)).status).toBe('published');
    expect((await course(slug2)).access).toBe('granted');
    const detail = await service.getForStudent(studentId, slug1);
    expect(detail.lessons.map((l) => l.slug)).toEqual(['l2', 'l3']);

    const empty = await importCourseManifest(prisma, manifest([], [lesson(0)]), { apply: true });
    expect(empty.refused.join()).toMatch(/aucune leçon/);
  });
});
