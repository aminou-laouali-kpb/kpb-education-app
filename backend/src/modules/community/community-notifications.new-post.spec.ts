import { NotificationDispatchService } from '../notifications/notification-dispatch.service';
import type { PushSenderService } from '../notifications/push-sender.service';
import type { PrismaService } from '../prisma/prisma.service';
import { CommunityNotificationsService, pushPreview } from './community-notifications.service';

/**
 * Nouvelle publication → annonce aux membres, et aperçu du texte dans la
 * notification d'une réponse. Le VRAI `NotificationDispatchService` tourne
 * (fil, heures calmes, plafond) contre une base factice.
 */
describe('Communauté : annonce d’une nouvelle publication, aperçu d’une réponse', () => {
  const NOON = new Date('2026-12-04T12:00:00Z'); // midi au Sénégal (UTC+0)
  const FLAG = 'KPB_COMMUNITY_NEW_POST_PUSH_ENABLED';
  const MAX = 'KPB_COMMUNITY_NEW_POST_DAILY_MAX';
  const saved = { flag: process.env[FLAG], max: process.env[MAX] };
  beforeEach(() => {
    process.env[FLAG] = 'true';
    delete process.env[MAX];
  });
  afterAll(() => {
    for (const [k, v] of [[FLAG, saved.flag], [MAX, saved.max]] as const) {
      if (v === undefined) delete process.env[k];
      else process.env[k] = v;
    }
  });

  type Member = { id: string; userId: string; optOut?: boolean; banned?: boolean; lang?: string };
  type FeedRow = Record<string, unknown> & { id: string; userId: string; kind: string; dedupeKey: string; createdAt: Date };

  function world(opts: {
    members: Member[];
    post?: Record<string, unknown> | null;
    blocks?: Array<{ blockerMemberId: string; blockedMemberId: string }>;
    feed?: Array<Partial<FeedRow>>;
    follows?: string[];
  }) {
    const feed: FeedRow[] = (opts.feed ?? []).map((f, i) => ({
      id: `old${i}`,
      userId: 'u',
      kind: 'community_new_post',
      dedupeKey: `old:${i}`,
      createdAt: NOON,
      ...f,
    })) as FeedRow[];
    const sent: Array<{ userId: string; title: string; body: string; data?: Record<string, string> }> = [];
    const client = {
      communityPost: { findUnique: async () => opts.post ?? null },
      communityFollow: { findMany: async () => (opts.follows ?? []).map((memberId) => ({ memberId })) },
      communityBlock: { findMany: async () => opts.blocks ?? [] },
      communityMember: {
        findMany: async ({ where, take, cursor }: any) => {
          if (where.id?.in) {
            return opts.members
              .filter((m) => where.id.in.includes(m.id))
              .map((m) => ({
                id: m.id,
                userId: m.userId,
                user: {
                  preferredLanguage: m.lang ?? 'fr',
                  countryOfResidence: 'SN',
                  disabledNotificationTypes: m.optOut ? ['community'] : [],
                },
              }));
          }
          // Liste paginée des membres à prévenir : la requête écarte les bannis.
          expect(where.sanctions.none.kind).toBe('ban');
          const all = opts.members.filter((m) => !m.banned).sort((a, b) => a.id.localeCompare(b.id));
          const from = cursor ? all.findIndex((m) => m.id === cursor.id) + 1 : 0;
          return all.slice(from, from + take).map((m) => ({ id: m.id }));
        },
      },
      userNotification: {
        createMany: async ({ data }: any) => {
          let count = 0;
          for (const d of data) {
            if (feed.some((f) => f.dedupeKey === d.dedupeKey)) continue;
            feed.push({ id: `row${feed.length + 1}`, createdAt: NOON, pushedAt: null, ...d });
            count += 1;
          }
          return { count };
        },
        findUnique: async ({ where }: any) => feed.find((f) => f.dedupeKey === where.dedupeKey) ?? null,
        findFirst: async () => null,
        count: async ({ where }: any) =>
          feed.filter(
            (f) => f.userId === where.userId && f.pushedAt instanceof Date && f.pushedAt >= where.pushedAt.gte,
          ).length,
        update: async ({ where, data }: any) => {
          const row = feed.find((f) => f.dedupeKey === where.dedupeKey || f.id === where.id);
          if (row) Object.assign(row, data);
          return row;
        },
        groupBy: async ({ where }: any) => {
          const counts = new Map<string, number>();
          for (const f of feed) {
            if (f.kind !== where.kind || !where.userId.in.includes(f.userId)) continue;
            if (f.createdAt < where.createdAt.gte) continue;
            counts.set(f.userId, (counts.get(f.userId) ?? 0) + 1);
          }
          return [...counts].map(([userId, n]) => ({ userId, _count: { _all: n } }));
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
    const svc = new CommunityNotificationsService(prisma, new NotificationDispatchService(prisma, push));
    return { svc, feed, sent };
  }

  const post = (over: Record<string, unknown> = {}) => ({
    id: 'post-1',
    title: 'Visa étudiant pour la Chine',
    body: 'Bonjour, quelqu’un a-t-il déjà fait la demande depuis Dakar ? Je cherche la liste des pièces.',
    type: 'question',
    status: 'visible',
    authorKind: 'member',
    authorMemberId: 'm-author',
    createdAt: NOON,
    ...over,
  });
  const three: Member[] = [
    { id: 'm-author', userId: 'u-author' },
    { id: 'm-b', userId: 'u-b' },
    { id: 'm-c', userId: 'u-c', lang: 'en' },
  ];

  it('prévient tous les membres sauf l’auteur, avec le titre et un extrait', async () => {
    const w = world({ members: three, post: post() });
    await w.svc.postPublished('post-1', NOON);
    expect(w.sent.map((s) => s.userId).sort()).toEqual(['u-b', 'u-c']);
    const fr = w.sent.find((s) => s.userId === 'u-b')!;
    expect(fr.title).toBe('Nouvelle question dans la communauté');
    expect(fr.body.startsWith('Visa étudiant pour la Chine — Bonjour, quelqu’un a-t-il déjà fait')).toBe(true);
    expect(fr.body.length).toBeLessThanOrEqual(140);
    expect(fr.data).toMatchObject({ route: '/community/posts/post-1', type: 'community_new_post', postId: 'post-1' });
    expect(w.sent.find((s) => s.userId === 'u-c')!.title).toBe('New question in the community');
    expect(w.feed.filter((f) => f.kind === 'community_new_post')).toHaveLength(2);
  });

  it('drapeau fermé : rien, ni push ni ligne', async () => {
    process.env[FLAG] = 'false';
    const w = world({ members: three, post: post() });
    w.svc.announceNewPost('post-1', NOON);
    await w.svc.pendingNewPost;
    await w.svc.postPublished('post-1', NOON);
    expect(w.sent).toHaveLength(0);
    expect(w.feed).toHaveLength(0);
  });

  it('une publication en attente de relecture n’est pas annoncée', async () => {
    const w = world({ members: three, post: post({ status: 'pending_review' }) });
    await w.svc.postPublished('post-1', NOON);
    expect(w.sent).toHaveLength(0);
  });

  it('une vieille publication remise en ligne n’est plus une nouveauté', async () => {
    const w = world({ members: three, post: post({ createdAt: new Date('2026-12-01T12:00:00Z') }) });
    await w.svc.postPublished('post-1', NOON);
    expect(w.sent).toHaveLength(0);
  });

  it('annoncée deux fois (publication puis validation) : un seul envoi par membre', async () => {
    const w = world({ members: three, post: post() });
    await w.svc.postPublished('post-1', NOON);
    await w.svc.postPublished('post-1', NOON);
    expect(w.sent).toHaveLength(2);
  });

  it('membre désinscrit de « communauté », membre banni, membre bloqué : rien pour eux', async () => {
    const w = world({
      members: [
        ...three,
        { id: 'm-off', userId: 'u-off', optOut: true },
        { id: 'm-ban', userId: 'u-ban', banned: true },
        { id: 'm-blk', userId: 'u-blk' },
      ],
      blocks: [{ blockerMemberId: 'm-blk', blockedMemberId: 'm-author' }],
      post: post(),
    });
    await w.svc.postPublished('post-1', NOON);
    expect(w.sent.map((s) => s.userId).sort()).toEqual(['u-b', 'u-c']);
    expect(w.feed.map((f) => f.userId).sort()).toEqual(['u-b', 'u-c']);
  });

  it('pas plus de 2 annonces par membre et par 24 h (réglable)', async () => {
    const two = [
      { userId: 'u-b', createdAt: new Date('2026-12-04T09:00:00Z') },
      { userId: 'u-b', createdAt: new Date('2026-12-04T10:00:00Z') },
    ];
    const w = world({ members: three, post: post(), feed: two });
    await w.svc.postPublished('post-1', NOON);
    expect(w.sent.map((s) => s.userId)).toEqual(['u-c']);

    process.env[MAX] = '5';
    const w2 = world({ members: three, post: post(), feed: two });
    await w2.svc.postPublished('post-1', NOON);
    expect(w2.sent.map((s) => s.userId).sort()).toEqual(['u-b', 'u-c']);
  });

  it('heures calmes : la ligne entre dans le fil, le push attend', async () => {
    const w = world({ members: three, post: post() });
    await w.svc.postPublished('post-1', new Date('2026-12-04T23:00:00Z'));
    expect(w.sent).toHaveLength(0);
    expect(w.feed).toHaveLength(2);
  });

  it('publication de l’équipe : titre dédié, tous les membres', async () => {
    const w = world({ members: three, post: post({ authorKind: 'kpb_team', authorMemberId: null, type: 'advice' }) });
    await w.svc.postPublished('post-1', NOON);
    expect(w.sent).toHaveLength(3);
    expect(w.sent[0].title).toBe('L’équipe KPB a publié dans la communauté');
  });

  it('au-delà d’une page de 500 membres, tout le monde est servi', async () => {
    const many: Member[] = Array.from({ length: 1201 }, (_, i) => ({
      id: `m-${String(i).padStart(5, '0')}`,
      userId: `u-${i}`,
    }));
    const w = world({ members: many, post: post({ authorMemberId: null, authorKind: 'kpb_team' }) });
    await w.svc.postPublished('post-1', NOON);
    expect(w.sent).toHaveLength(1201);
  });

  it('réponse : la notification montre le texte de la réponse, pas le titre', async () => {
    const w = world({ members: three });
    await w.svc.replyPosted({
      post: { id: 'post-1', title: 'Visa étudiant', type: 'question', authorMemberId: 'm-author' },
      reply: { id: 'rep-1', authorMemberId: 'm-b', body: 'Oui, il faut le formulaire JW202 et   le certificat médical.' },
      now: NOON,
    });
    expect(w.sent).toHaveLength(1);
    expect(w.sent[0].title).toBe('Nouvelle réponse à ta question');
    expect(w.sent[0].body).toBe('Oui, il faut le formulaire JW202 et le certificat médical.');
  });

  it('réponse sans texte transmis : on garde le titre de la publication', async () => {
    const w = world({ members: three });
    await w.svc.replyPosted({
      post: { id: 'post-1', title: 'Visa étudiant', type: 'question', authorMemberId: 'm-author' },
      reply: { id: 'rep-1', authorMemberId: 'm-b' },
      now: NOON,
    });
    expect(w.sent[0].body).toBe('« Visa étudiant »');
  });

  it('aperçu : une ligne, 120 caractères au plus, coupé proprement', () => {
    const long = `Première phrase.\n\n${'mot '.repeat(80)}`;
    const p = pushPreview(long);
    expect(p.length).toBeLessThanOrEqual(120);
    expect(p).not.toContain('\n');
    expect(p.endsWith('…')).toBe(true);
  });
});
