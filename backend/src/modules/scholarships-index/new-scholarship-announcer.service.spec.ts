import { NotificationDispatchService } from '../notifications/notification-dispatch.service';
import type { PushSenderService } from '../notifications/push-sender.service';
import type { PrismaService } from '../prisma/prisma.service';
import { NewScholarshipAnnouncerService } from './new-scholarship-announcer.service';

/**
 * Le VRAI `NotificationDispatchService` tourne contre une base factice : on
 * vérifie ce qui partirait, à qui, et qu'un second passage ne renvoie rien.
 */
describe('Nouvelle bourse → annonce à tous les comptes', () => {
  const NOON_UTC = new Date('2026-12-04T12:00:00Z');
  const KEYS = [
    'KPB_NEW_SCHOLARSHIP_PUSH_ENABLED',
    'KPB_NEW_SCHOLARSHIP_HOUR',
    'KPB_NEW_SCHOLARSHIP_MAX_AGE_DAYS',
  ] as const;
  const saved = KEYS.map((k) => process.env[k]);
  beforeEach(() => {
    process.env.KPB_NEW_SCHOLARSHIP_PUSH_ENABLED = 'true';
    delete process.env.KPB_NEW_SCHOLARSHIP_HOUR;
    delete process.env.KPB_NEW_SCHOLARSHIP_MAX_AGE_DAYS;
  });
  afterAll(() => {
    KEYS.forEach((k, i) => {
      if (saved[i] === undefined) delete process.env[k];
      else process.env[k] = saved[i];
    });
  });

  type User = {
    id: string;
    accountType?: string;
    preferredLanguage?: string;
    countryOfResidence?: string;
    disabledNotificationTypes?: string[];
  };
  type Sch = {
    id: string;
    nameFr: string;
    nameEn: string;
    countryNameFr: string | null;
    countryNameEn: string | null;
    createdAt: Date;
    isActive?: boolean;
    moderationStatus?: string;
    lastVerifiedAt?: Date | null;
    deadlineAt?: Date | null;
  };

  const sch = (id: string, daysOld: number, over: Partial<Sch> = {}): Sch => ({
    id,
    nameFr: `Bourse ${id}`,
    nameEn: `Scholarship ${id}`,
    countryNameFr: 'Chine',
    countryNameEn: 'China',
    createdAt: new Date(NOON_UTC.getTime() - daysOld * 86_400_000),
    isActive: true,
    moderationStatus: 'approved',
    lastVerifiedAt: NOON_UTC,
    deadlineAt: null,
    ...over,
  });

  function world(users: User[], scholarships: Sch[]) {
    const feed: Array<Record<string, any>> = [];
    const sent: Array<{ userId: string; title: string; body: string; data?: Record<string, string> }> = [];
    const client = {
      scholarship: {
        findMany: async ({ where }: any) =>
          scholarships
            .filter(
              (s) =>
                // La règle publique, appliquée pour de vrai sur la base factice.
                s.isActive === where.isActive &&
                s.moderationStatus === where.moderationStatus &&
                s.lastVerifiedAt != null &&
                (s.deadlineAt == null || s.deadlineAt >= where.OR[1].deadlineAt.gte) &&
                s.createdAt >= where.createdAt.gte,
            )
            .sort((a, b) => b.createdAt.getTime() - a.createdAt.getTime()),
      },
      userProfile: {
        findMany: async ({ where }: any) => {
          // Tous les types de compte : la requête ne filtre PAS sur `accountType`.
          expect(where.accountType).toBeUndefined();
          const off = where.NOT.disabledNotificationTypes.has;
          return users.filter((u) => !(u.disabledNotificationTypes ?? []).includes(off));
        },
      },
      userNotification: {
        createMany: async ({ data }: any) => {
          let count = 0;
          for (const d of data) {
            if (feed.some((f) => f.dedupeKey === d.dedupeKey)) continue;
            feed.push({ id: `row${feed.length + 1}`, pushedAt: null, ...d });
            count += 1;
          }
          return { count };
        },
        findMany: async ({ where }: any) =>
          feed.filter(
            (f) =>
              f.kind === where.kind &&
              where.userId.in.includes(f.userId) &&
              where.scholarshipId.in.includes(f.scholarshipId),
          ),
        findUnique: async ({ where }: any) => feed.find((f) => f.dedupeKey === where.dedupeKey) ?? null,
        count: async ({ where }: any) =>
          feed.filter(
            (f) => f.userId === where.userId && f.pushedAt instanceof Date && f.pushedAt >= where.pushedAt.gte,
          ).length,
        update: async ({ where, data }: any) => {
          const row = feed.find((f) => f.dedupeKey === where.dedupeKey);
          if (row) Object.assign(row, data);
          return row;
        },
      },
    };
    const prisma = {
      isEnabled: true,
      execute: async (fn: (c: unknown) => unknown) => fn(client),
    } as unknown as PrismaService;
    const push = {
      isConfigured: true,
      sendToUser: async (userId: string, title: string, body: string, data?: Record<string, string>) => {
        sent.push({ userId, title, body, data });
        return true;
      },
    } as unknown as PushSenderService;
    const svc = new NewScholarshipAnnouncerService(prisma, new NotificationDispatchService(prisma, push));
    return { svc, feed, sent };
  }

  const sn: User = { id: 'u-sn', countryOfResidence: 'SN', preferredLanguage: 'fr' }; // UTC+0

  it('une bourse nouvelle : chaque compte la reçoit à midi, heure locale, avec son nom', async () => {
    const w = world([sn, { id: 'u-parent', accountType: 'parent', countryOfResidence: 'SN', preferredLanguage: 'en' }], [sch('csc', 1)]);
    const out = await w.svc.announce(NOON_UTC);
    expect(out).toEqual({ pushed: 2, users: 2 });
    const fr = w.sent.find((s) => s.userId === 'u-sn')!;
    expect(fr.title).toBe('🎓 Nouvelle bourse dans l’app');
    expect(fr.body).toBe('Bourse csc — Chine. Regarde si elle est pour toi.');
    expect(fr.data).toMatchObject({ route: '/scholarships/csc', type: 'new_scholarship', scholarshipId: 'csc' });
    expect(w.sent.find((s) => s.userId === 'u-parent')!.title).toBe('🎓 New scholarship in the app');
  });

  it('drapeau fermé (défaut) : rien ne part', async () => {
    delete process.env.KPB_NEW_SCHOLARSHIP_PUSH_ENABLED;
    const w = world([sn], [sch('csc', 1)]);
    expect(await w.svc.announce(NOON_UTC)).toEqual({ pushed: 0, users: 0 });
    expect(w.sent).toHaveLength(0);
    expect(w.feed).toHaveLength(0);
  });

  it('pas l’heure locale : on attend ; l’heure est réglable', async () => {
    const w = world([sn], [sch('csc', 1)]);
    await w.svc.announce(new Date('2026-12-04T11:00:00Z'));
    expect(w.sent).toHaveLength(0);
    process.env.KPB_NEW_SCHOLARSHIP_HOUR = '11';
    await w.svc.announce(new Date('2026-12-04T11:00:00Z'));
    expect(w.sent).toHaveLength(1);
  });

  it('rejouer le passage, ou le lendemain : la même bourse n’est jamais renvoyée', async () => {
    const w = world([sn], [sch('csc', 1)]);
    await w.svc.announce(NOON_UTC);
    await w.svc.announce(NOON_UTC);
    await w.svc.announce(new Date('2026-12-05T12:00:00Z'));
    expect(w.sent).toHaveLength(1);
    expect(w.feed).toHaveLength(1);
  });

  it('plusieurs bourses nouvelles : UN push groupé, une ligne de fil par bourse', async () => {
    const w = world([sn], [sch('a', 1), sch('b', 2), sch('c', 3)]);
    await w.svc.announce(NOON_UTC);
    expect(w.sent).toHaveLength(1);
    expect(w.sent[0].title).toBe('🎓 3 nouvelles bourses dans l’app');
    expect(w.sent[0].body).toBe('Bourse a, Bourse b… Regarde si l’une est pour toi.');
    expect(w.sent[0].data).toMatchObject({ route: '/scholarships', count: '3' });
    expect(w.feed.map((f) => f.scholarshipId).sort()).toEqual(['a', 'b', 'c']);
    expect(w.feed.filter((f) => f.pushedAt)).toHaveLength(1);
  });

  it('une bourse arrivée après une première annonce est annoncée seule le lendemain', async () => {
    const list = [sch('a', 1)];
    const w = world([sn], list);
    await w.svc.announce(NOON_UTC);
    list.push(sch('b', 0));
    await w.svc.announce(new Date('2026-12-05T12:00:00Z'));
    expect(w.sent).toHaveLength(2);
    expect(w.sent[1].title).toBe('🎓 Nouvelle bourse dans l’app');
    expect(w.sent[1].data?.scholarshipId).toBe('b');
  });

  it('fiche non publique (en attente, inactive, non vérifiée, expirée) ou ancienne : pas annoncée', async () => {
    const w = world(
      [sn],
      [
        sch('pending', 1, { moderationStatus: 'pending' }),
        sch('inactive', 1, { isActive: false }),
        sch('unverified', 1, { lastVerifiedAt: null }),
        sch('expired', 1, { deadlineAt: new Date('2026-12-01T00:00:00Z') }),
        sch('old', 20),
      ],
    );
    expect(await w.svc.announce(NOON_UTC)).toEqual({ pushed: 0, users: 0 });
    expect(w.feed).toHaveLength(0);
  });

  it('compte désinscrit de « nouvelles bourses » : ni push ni ligne', async () => {
    const w = world([{ ...sn, disabledNotificationTypes: ['new_scholarship'] }], [sch('csc', 1)]);
    await w.svc.announce(NOON_UTC);
    expect(w.sent).toHaveLength(0);
    expect(w.feed).toHaveLength(0);
  });

  it('plafond de push atteint : la ligne entre dans le fil, sans push, et n’est pas renvoyée', async () => {
    const w = world([sn], [sch('csc', 1)]);
    for (let i = 0; i < 3; i += 1) {
      w.feed.push({ id: `p${i}`, userId: 'u-sn', kind: 'x', dedupeKey: `x${i}`, pushedAt: NOON_UTC });
    }
    await w.svc.announce(NOON_UTC);
    expect(w.sent).toHaveLength(0);
    expect(w.feed.filter((f) => f.kind === 'new_scholarship')).toHaveLength(1);
    await w.svc.announce(new Date('2026-12-05T12:00:00Z'));
    expect(w.sent).toHaveLength(0);
  });
});
