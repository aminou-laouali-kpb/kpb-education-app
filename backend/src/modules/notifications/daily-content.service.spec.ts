import type { ParcoursService } from '../parcours/parcours.service';
import type { PrismaService } from '../prisma/prisma.service';
import type { DailyScholarshipService } from '../scholarships-index/daily-scholarship.service';
import { DailyContentService } from './daily-content.service';
import { NotificationDispatchService } from './notification-dispatch.service';
import type { PushSenderService } from './push-sender.service';

/**
 * Une notification par jour, au thème tournant. Le VRAI dispatcher tourne
 * (fil, heures calmes, plafond, une ligne par élève et par jour).
 */
describe('Rendez-vous du jour (notification quotidienne tournante)', () => {
  const KEYS = ['KPB_DAILY_CONTENT_ENABLED', 'KPB_DAILY_CONTENT_HOUR', 'KPB_DAILY_SCHOLARSHIP_ENABLED'] as const;
  const saved = KEYS.map((k) => process.env[k]);
  beforeEach(() => {
    process.env.KPB_DAILY_CONTENT_ENABLED = 'true';
    delete process.env.KPB_DAILY_CONTENT_HOUR;
    delete process.env.KPB_DAILY_SCHOLARSHIP_ENABLED;
  });
  afterAll(() => {
    KEYS.forEach((k, i) => {
      if (saved[i] === undefined) delete process.env[k];
      else process.env[k] = saved[i];
    });
  });

  type User = {
    id: string;
    accountType: string;
    preferredLanguage: string;
    countryOfResidence: string;
    disabledNotificationTypes: string[];
  };
  const student = (id: string, over: Partial<User> = {}): User => ({
    id,
    accountType: 'student',
    preferredLanguage: 'fr',
    countryOfResidence: 'SN', // UTC+0
    disabledNotificationTypes: [],
    ...over,
  });

  const COUNTRIES = [
    { id: 'c-cn', flagEmoji: '🇨🇳', nameFr: 'Chine', nameEn: 'China', taglineFr: 'Des bourses complètes chaque année.', taglineEn: 'Full scholarships every year.' },
    { id: 'c-fr', flagEmoji: '🇫🇷', nameFr: 'France', nameEn: 'France', taglineFr: '', taglineEn: '' },
  ];
  const STORIES = [
    { slug: 'awa-pekin', kind: 'video', personName: 'Awa Diallo', hook: { fr: 'De Niamey à Pékin', en: 'From Niamey to Beijing' }, title: { fr: 'Awa', en: 'Awa' } },
    { slug: 'ibrahim-lyon', kind: 'text', personName: '', hook: { fr: '', en: '' }, title: { fr: 'Réussir sa licence à Lyon', en: 'Succeeding in Lyon' } },
  ];
  const SCHOLARSHIP = { id: 'sch-1', nameFr: 'Bourse CSC', nameEn: 'CSC Scholarship', countryNameFr: 'Chine', countryNameEn: 'China', deadlineAt: null };

  function world(opts: {
    users: User[];
    scholarship?: typeof SCHOLARSHIP | null;
    countries?: typeof COUNTRIES;
    stories?: typeof STORIES;
  }) {
    const feed: Array<Record<string, any>> = [];
    const sent: Array<{ userId: string; title: string; body: string; data?: Record<string, string> }> = [];
    const client = {
      userProfile: {
        findMany: async ({ where }: any) =>
          opts.users.filter(
            (u) =>
              u.accountType === where.accountType &&
              !u.disabledNotificationTypes.includes(where.NOT.disabledNotificationTypes.has),
          ),
      },
      country: {
        findMany: async ({ where }: any) => {
          expect(where).toEqual({ isActive: true });
          return opts.countries ?? COUNTRIES;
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
    const scholarships = {
      pickForDate: async () => (opts.scholarship === undefined ? SCHOLARSHIP : opts.scholarship),
    } as unknown as DailyScholarshipService;
    const parcours = {
      listPublic: async () => ({ items: opts.stories ?? STORIES }),
    } as unknown as ParcoursService;
    const svc = new DailyContentService(prisma, scholarships, parcours, new NotificationDispatchService(prisma, push));
    return { svc, feed, sent };
  }

  // Trois jours consécutifs dont les numéros de jour valent 0, 1, 2 modulo 3.
  const DAY = 86_400_000;
  const base = Math.ceil(Date.UTC(2026, 11, 4) / DAY / 3) * 3 * DAY; // un jour « bourse »
  const at18 = (dayOffset: number) => new Date(base + dayOffset * DAY + 18 * 3_600_000);

  it('trois jours de suite : bourse, destination, parcours — puis ça recommence', async () => {
    const w = world({ users: [student('u1')] });
    for (const d of [0, 1, 2, 3]) await w.svc.sendDaily(at18(d));
    expect(w.sent.map((s) => s.data?.theme)).toEqual(['scholarship', 'destination', 'story', 'scholarship']);
    expect(w.sent[0]).toMatchObject({ title: '🎓 La bourse du jour', body: 'Bourse CSC — Chine. À découvrir avant la date limite.' });
    expect(w.sent[0].data).toMatchObject({ route: '/scholarships/sch-1', type: 'daily_content' });
    expect(w.sent[1].title).toMatch(/Destination du jour : /);
    expect(w.sent[1].data?.route).toMatch(/^\/destinations\/c-/);
    expect(w.sent[2].data?.route).toMatch(/^\/parcours\//);
  });

  it('à chaque retour d’un thème, le contenu avance (pas deux fois la même destination)', async () => {
    const w = world({ users: [student('u1')] });
    await w.svc.sendDaily(at18(1));
    await w.svc.sendDaily(at18(4));
    expect(w.sent.map((s) => s.data?.countryId).sort()).toEqual(['c-cn', 'c-fr']);
  });

  it('vidéo ou récit écrit : le titre le dit ; sans accroche on prend le titre', async () => {
    const w = world({ users: [student('u1')] });
    await w.svc.sendDaily(at18(2));
    await w.svc.sendDaily(at18(5));
    const video = w.sent.find((s) => s.data?.storySlug === 'awa-pekin')!;
    const text = w.sent.find((s) => s.data?.storySlug === 'ibrahim-lyon')!;
    expect(video).toMatchObject({ title: '🎬 La vidéo du jour', body: 'Awa Diallo — De Niamey à Pékin' });
    expect(text).toMatchObject({ title: '✨ Le parcours du jour', body: 'Réussir sa licence à Lyon' });
  });

  it('thème vide ce jour-là : le suivant prend la place ; tout vide : rien', async () => {
    const w = world({ users: [student('u1')], scholarship: null });
    await w.svc.sendDaily(at18(0));
    expect(w.sent[0].data?.theme).toBe('destination');
    const empty = world({ users: [student('u1')], scholarship: null, countries: [], stories: [] });
    expect(await empty.svc.sendDaily(at18(0))).toEqual({ inWindow: 1, pushed: 0 });
    expect(empty.feed).toHaveLength(0);
  });

  it('une seule par jour et par élève, même si le passage est rejoué', async () => {
    const w = world({ users: [student('u1')] });
    await w.svc.sendDaily(at18(0));
    await w.svc.sendDaily(at18(0));
    expect(w.sent).toHaveLength(1);
    expect(w.feed).toHaveLength(1);
  });

  it('18 h LOCALES : Niamey (UTC+1) reçoit à 17 h UTC, Dakar à 18 h UTC ; heure réglable', async () => {
    const w = world({ users: [student('dakar'), student('niamey', { countryOfResidence: 'NE' })] });
    await w.svc.sendDaily(new Date(base + 17 * 3_600_000));
    expect(w.sent.map((s) => s.userId)).toEqual(['niamey']);
    await w.svc.sendDaily(at18(0));
    expect(w.sent.map((s) => s.userId)).toEqual(['niamey', 'dakar']);
    process.env.KPB_DAILY_CONTENT_HOUR = '9';
    const w2 = world({ users: [student('dakar')] });
    await w2.svc.sendDaily(new Date(base + 9 * 3_600_000));
    expect(w2.sent).toHaveLength(1);
  });

  it('drapeau fermé (défaut), élève désinscrit, compte parent : rien', async () => {
    delete process.env.KPB_DAILY_CONTENT_ENABLED;
    const off = world({ users: [student('u1')] });
    expect(await off.svc.sendDaily(at18(0))).toEqual({ inWindow: 0, pushed: 0 });
    process.env.KPB_DAILY_CONTENT_ENABLED = 'true';
    const w = world({
      users: [
        student('out', { disabledNotificationTypes: ['daily_content'] }),
        student('parent', { accountType: 'parent' }),
      ],
    });
    await w.svc.sendDaily(at18(0));
    expect(w.sent).toHaveLength(0);
    expect(w.feed).toHaveLength(0);
  });

  it('« bourse du jour » historique allumée : ce rendez-vous lui laisse le thème bourse', async () => {
    process.env.KPB_DAILY_SCHOLARSHIP_ENABLED = 'true';
    const w = world({ users: [student('u1')] });
    for (const d of [0, 1, 2, 3]) await w.svc.sendDaily(at18(d));
    expect(w.sent.map((s) => s.data?.theme)).not.toContain('scholarship');
    expect(w.sent).toHaveLength(4);
  });

  it('élève anglophone : textes en anglais', async () => {
    const w = world({ users: [student('u1', { preferredLanguage: 'en' })] });
    await w.svc.sendDaily(at18(1));
    expect(w.sent[0].title).toMatch(/Destination of the day: /);
  });

  it('plafond de push du jour atteint : ligne dans le fil, pas de push', async () => {
    const w = world({ users: [student('u1')] });
    for (let i = 0; i < 3; i += 1) {
      w.feed.push({ id: `p${i}`, userId: 'u1', dedupeKey: `x${i}`, pushedAt: at18(0) });
    }
    expect(await w.svc.sendDaily(at18(0))).toEqual({ inWindow: 1, pushed: 0 });
    expect(w.feed.filter((f) => f.kind === 'daily_content')).toHaveLength(1);
  });
});
