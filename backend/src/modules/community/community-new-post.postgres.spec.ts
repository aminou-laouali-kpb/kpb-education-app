import { randomUUID } from 'node:crypto';

import { PrismaClient } from '@prisma/client';

import { NotificationDispatchService } from '../notifications/notification-dispatch.service';
import type { PushSenderService } from '../notifications/push-sender.service';
import type { PrismaService } from '../prisma/prisma.service';
import { NewScholarshipAnnouncerService } from '../scholarships-index/new-scholarship-announcer.service';
import { CommunityNotificationsService } from './community-notifications.service';

const describePostgres =
  process.env.KPB_RUN_POSTGRES_INTEGRATION === 'true' ? describe : describe.skip;

/**
 * Les requêtes des nouvelles annonces contre le VRAI schéma : filtre des
 * membres bannis (relation `sanctions`), blocages, comptage par membre
 * (`groupBy`), et la lecture « déjà annoncée » des nouvelles bourses. Les
 * règles elles-mêmes sont couvertes par les specs à base factice.
 */
describePostgres('Notifications automatiques — PostgreSQL', () => {
  const prisma = new PrismaClient();
  const sfx = `n${randomUUID().slice(0, 7)}`;
  const prismaService = {
    isEnabled: true,
    execute: async <T>(op: (c: PrismaClient) => Promise<T>) => op(prisma),
  } as unknown as PrismaService;
  const sent: Array<{ userId: string; title: string; body: string }> = [];
  const push = {
    isConfigured: true,
    sendToUser: async (userId: string, title: string, body: string) => {
      sent.push({ userId, title, body });
      return true;
    },
  } as unknown as PushSenderService;
  const dispatcher = new NotificationDispatchService(prismaService, push);
  const community = new CommunityNotificationsService(prismaService, dispatcher);
  const announcer = new NewScholarshipAnnouncerService(prismaService, dispatcher);

  // Midi au Sénégal (UTC+0) : hors heures calmes, et l'heure d'envoi par défaut
  // des nouvelles bourses.
  const now = new Date();
  now.setUTCHours(12, 0, 0, 0);
  const users = ['author', 'bob', 'carol', 'banned', 'blocker', 'optout'].map((k) => `${k}-${sfx}`);
  const member: Record<string, string> = {};
  const scholarshipId = `sch-${sfx}`;
  const countryId = `cty-${sfx}`;
  let postId = '';
  const env = {
    post: process.env.KPB_COMMUNITY_NEW_POST_PUSH_ENABLED,
    sch: process.env.KPB_NEW_SCHOLARSHIP_PUSH_ENABLED,
  };

  beforeAll(async () => {
    process.env.KPB_COMMUNITY_NEW_POST_PUSH_ENABLED = 'true';
    process.env.KPB_NEW_SCHOLARSHIP_PUSH_ENABLED = 'true';
    for (const id of users) {
      await prisma.userProfile.create({
        data: {
          id,
          accountType: 'student',
          preferredLanguage: 'fr',
          fullName: 'Élève Test',
          email: `${id}@gmail.com`,
          phone: '+221 70 000 00 00',
          countryOfResidence: 'SN',
          disabledNotificationTypes: id.startsWith('optout') ? ['community', 'new_scholarship'] : [],
        },
      });
      const m = await prisma.communityMember.create({
        data: { userId: id, charterVersion: 'test', charterAcceptedAt: now },
      });
      member[id.split('-')[0]] = m.id;
    }
    await prisma.communitySanction.create({
      data: { memberId: member.banned, kind: 'ban', reason: 'test', createdByAdminId: `adm-${sfx}`, createdByName: 'Admin' },
    });
    await prisma.communityBlock.create({
      data: { blockerMemberId: member.blocker, blockedMemberId: member.author },
    });
    const post = await prisma.communityPost.create({
      data: {
        type: 'question',
        title: `Visa étudiant ${sfx}`,
        body: 'Quelqu’un a-t-il déjà fait la demande depuis Dakar ? Je cherche la liste des pièces.',
        authorKind: 'member',
        authorMemberId: member.author,
        status: 'visible',
        lastActivityAt: now,
        createdAt: now,
      },
    });
    postId = post.id;
  });

  afterAll(async () => {
    await prisma.userNotification.deleteMany({ where: { userId: { in: users } } });
    await prisma.communityPost.deleteMany({ where: { id: postId } });
    await prisma.communityMember.deleteMany({ where: { userId: { in: users } } });
    await prisma.userProfile.deleteMany({ where: { id: { in: users } } });
    await prisma.scholarship.deleteMany({ where: { id: scholarshipId } });
    await prisma.country.deleteMany({ where: { id: countryId } });
    await prisma.$disconnect();
    for (const [k, v] of [
      ['KPB_COMMUNITY_NEW_POST_PUSH_ENABLED', env.post],
      ['KPB_NEW_SCHOLARSHIP_PUSH_ENABLED', env.sch],
    ] as const) {
      if (v === undefined) delete process.env[k];
      else process.env[k] = v;
    }
  });

  const mine = <T extends { userId: string }>(rows: T[]) => rows.filter((r) => users.includes(r.userId));

  it('nouvelle publication : annoncée aux membres, sauf auteur, banni, bloqueur et désinscrit', async () => {
    await community.postPublished(postId, now);
    await community.postPublished(postId, now); // rejouée : rien de plus
    const rows = await prisma.userNotification.findMany({
      where: { kind: 'community_new_post', userId: { in: users } },
    });
    expect(rows.map((r) => r.userId).sort()).toEqual([`bob-${sfx}`, `carol-${sfx}`].sort());
    expect(rows[0]).toMatchObject({
      titleFr: 'Nouvelle question dans la communauté',
      route: `/community/posts/${postId}`,
    });
    expect(rows[0].bodyFr.startsWith(`Visa étudiant ${sfx} — Quelqu’un a-t-il déjà fait`)).toBe(true);
    expect(rows.every((r) => r.pushedAt !== null)).toBe(true);
    expect(mine(sent).filter((s) => s.title === 'Nouvelle question dans la communauté')).toHaveLength(2);
  });

  it('nouvelle bourse publique : annoncée une fois à chaque compte non désinscrit', async () => {
    await prisma.country.create({
      data: {
        id: countryId,
        code: `Y${sfx.slice(0, 5)}`.toUpperCase(),
        nameFr: `Pays ${sfx}`,
        nameEn: `Land ${sfx}`,
        whyStudyFr: '-',
        whyStudyEn: '-',
        tuitionRangeFr: '-',
        tuitionRangeEn: '-',
        livingCostRangeFr: '-',
        livingCostRangeEn: '-',
        visaOverviewFr: '-',
        visaOverviewEn: '-',
        admissionDifficultyFr: '-',
        admissionDifficultyEn: '-',
        popularFieldIds: [],
      },
    });
    await prisma.scholarship.create({
      data: {
        id: scholarshipId,
        nameFr: `Bourse test ${sfx}`,
        nameEn: `Test scholarship ${sfx}`,
        countryId,
        countryNameFr: 'Chine',
        countryNameEn: 'China',
        levelEligibleFr: 'Master',
        levelEligibleEn: 'Master',
        typeOfFundingFr: 'Complète',
        typeOfFundingEn: 'Full',
        deadlineLabelFr: 'Janvier',
        deadlineLabelEn: 'January',
        keyRequirementsFr: [],
        keyRequirementsEn: [],
        relatedFieldIds: [],
        isActive: true,
        moderationStatus: 'approved',
        lastVerifiedAt: now,
        createdAt: now,
      },
    });
    await announcer.announce(now);
    await announcer.announce(now);
    const rows = await prisma.userNotification.findMany({
      where: { kind: 'new_scholarship', scholarshipId, userId: { in: users } },
    });
    // Tous sauf le désinscrit (5 comptes), une ligne chacun.
    expect(rows).toHaveLength(5);
    expect(rows.map((r) => r.userId)).not.toContain(`optout-${sfx}`);
  });
});
