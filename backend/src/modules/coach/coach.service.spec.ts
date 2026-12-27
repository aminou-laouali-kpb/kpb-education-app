import { MessageEvent, NotFoundException } from '@nestjs/common';
import { Observable } from 'rxjs';

import { LlmService, LlmUnavailableError } from '../ai/llm.service';
import { PrismaService } from '../prisma/prisma.service';
import { CoachQuotaService } from './coach-quota.service';
import { COACH_MESSAGE_MAX_LENGTH, CoachService } from './coach.service';

/**
 * Guards the IDOR fix: a coach conversation must only be readable by its owner.
 * Prisma is stubbed to null so the service uses its in-memory conversation path.
 */
describe('CoachService — conversation ownership', () => {
  function makeService(): CoachService {
    const llm = {} as unknown as LlmService;
    const quota = {
      getQuota: () => ({ remaining: 5, limit: 5, allowed: true }),
    } as unknown as CoachQuotaService;
    const prisma = {
      tryExecute: async () => null,
    } as unknown as PrismaService;
    return new CoachService(llm, quota, prisma);
  }

  it('returns messages for the conversation owner', async () => {
    const service = makeService();
    const created = await service.createConversation('user-a', {
      fullName: 'Aïcha',
    });
    const messages = await service.getMessages(created.conversationId, 'user-a');
    expect(messages.length).toBeGreaterThan(0);
  });

  it("rejects another user's conversation as not found", async () => {
    const service = makeService();
    const created = await service.createConversation('user-a', {
      fullName: 'Aïcha',
    });
    await expect(
      service.getMessages(created.conversationId, 'user-b'),
    ).rejects.toBeInstanceOf(NotFoundException);
  });
});

/**
 * Guards the AI-processing consent gate (KPB-66): when the authoritative
 * profile has not opted into AI processing, streamReply must refuse BEFORE any
 * PII reaches the LLM; when it has, the turn proceeds and streams tokens.
 */
describe('CoachService — AI consent gate', () => {
  type Events = Array<Record<string, unknown>>;

  function collect(obs: Observable<MessageEvent>): Promise<Events> {
    return new Promise((resolve) => {
      const events: Events = [];
      obs.subscribe({
        next: (e) => events.push(e.data as Record<string, unknown>),
        complete: () => resolve(events),
      });
    });
  }

  // Prisma stub that runs the caller's callback against a fake client; all
  // tables return null (→ in-memory conversation path) except userProfile,
  // whose consent/birth-date values are parameterized per test.
  function makeService(
    aiConsentedAt: Date | null,
    profileExtra: {
      birthDate?: Date | null;
      guardianConsentedAt?: Date | null;
    } = {},
  ) {
    const llm = {
       
      async *streamText() {
        yield 'Je peux ';
        yield 'aider.';
      },
    } as unknown as LlmService;
    const quota = {
      getQuota: () => ({ remaining: 5, limit: 5, allowed: true }),
      consume: () => ({ allowed: true, remaining: 4, limit: 5 }),
    } as unknown as CoachQuotaService;
    const fakeClient = {
      coachConversation: {
        findUnique: async () => null,
        create: async () => null,
        update: async () => null,
      },
      coachMessage: { create: async () => null },
      country: { findMany: async () => null },
      scholarship: { findMany: async () => null },
      userProfile: {
        findUnique: async () => ({
          aiConsentedAt,
          birthDate:
            'birthDate' in profileExtra
              ? (profileExtra.birthDate ?? null)
              : new Date('2000-01-01T00:00:00.000Z'),
          guardianConsentedAt: profileExtra.guardianConsentedAt ?? null,
        }),
      },
    };
    const prisma = {
      tryExecute: async (fn: (c: typeof fakeClient) => unknown) => fn(fakeClient),
    } as unknown as PrismaService;
    return new CoachService(llm, quota, prisma);
  }

  it('blocks the turn with ai_consent_required when consent is absent', async () => {
    const service = makeService(null);
    const created = await service.createConversation('user-a', {});
    const events = await collect(
      service.streamReply({
        conversationId: created.conversationId,
        userId: 'user-a',
        message: 'Quel budget pour le Canada ?',
        profile: { preferredLanguage: 'fr' },
      }),
    );
    expect(events).toHaveLength(1);
    expect(events[0]).toMatchObject({
      type: 'error',
      code: 'ai_consent_required',
    });
    // The LLM must never have been reached.
    expect(events.some((e) => e.type === 'token')).toBe(false);
  });

  // L'app affiche la phrase telle quelle : l'élève lisait « AI processing
  // consent required. » dans la bulle.
  describe("la phrase d'un refus suit la langue de l'élève", () => {
    const refusals: Array<
      [string, Date | null, { birthDate?: Date | null }, string, string]
    > = [
      ['ai_consent_required', null, {}, 'reçu ton accord', 'your consent'],
      [
        'age_verification_required',
        new Date(),
        { birthDate: null },
        'ta date de naissance',
        'your date of birth',
      ],
      [
        'guardian_consent_required',
        new Date(),
        { birthDate: new Date() },
        'ton parent ou tuteur',
        "your parent or guardian's consent",
      ],
    ];

    it.each(refusals)('%s', async (code, consent, extra, fr, en) => {
      const service = makeService(consent, extra);
      const created = await service.createConversation('user-a', {});
      for (const [preferredLanguage, sentence] of [
        ['fr', fr],
        ['en', en],
      ]) {
        const events = await collect(
          service.streamReply({
            conversationId: created.conversationId,
            userId: 'user-a',
            message: 'Bonjour',
            profile: { preferredLanguage },
          }),
        );
        expect(events).toEqual([
          { type: 'error', code, message: expect.stringContaining(sentence) },
        ]);
        // L'app prendrait une phrase qui dit « quota » pour la limite de la
        // semaine, et fermerait le chat.
        expect(events[0].message).not.toMatch(/quota/i);
      }
    });

    it("conversation introuvable : sans l'identifiant", async () => {
      const service = makeService(new Date());
      for (const [preferredLanguage, sentence] of [
        ['fr', "Cette conversation ne s'ouvre pas pour le moment"],
        ['en', "This conversation can't be opened right now"],
      ]) {
        const events = await collect(
          service.streamReply({
            conversationId: 'inconnue-42',
            userId: 'user-a',
            message: 'Bonjour',
            profile: { preferredLanguage },
          }),
        );
        expect(events).toEqual([
          { type: 'error', message: expect.stringContaining(sentence) },
        ]);
        expect(events[0].message).not.toContain('inconnue-42');
      }
    });
  });

  it('streams the reply once AI consent is present', async () => {
    const service = makeService(new Date());
    const created = await service.createConversation('user-a', {});
    const events = await collect(
      service.streamReply({
        conversationId: created.conversationId,
        userId: 'user-a',
        message: 'Bonjour',
        profile: { preferredLanguage: 'fr' },
      }),
    );
    expect(events.some((e) => e.type === 'token')).toBe(true);
    expect(events.some((e) => e.type === 'done')).toBe(true);
    expect(events.some((e) => e.code === 'ai_consent_required')).toBe(false);
  });

  // ── Panne du fournisseur (audit avant la 59) ──────────────────────────────
  //
  // Le quota est décompté AVANT l'appel au modèle. Quand le fournisseur ne
  // répondait pas, le service IA rendait sa phrase de panne comme une réponse :
  // l'élève perdait un de ses 5 messages de la semaine, et la phrase était
  // gardée dans l'historique puis renvoyée au modèle aux tours suivants.
  it('une panne du fournisseur rend le message décompté et ne garde pas de fausse réponse', async () => {
    const refunds: string[] = [];
    const appended: string[] = [];
    let asked: Record<string, unknown> | undefined;
    const llm = {
      async *streamText(params: Record<string, unknown>) {
        asked = params;
        // Panne avant toute réponse 200 : rien de facturé.
        throw new LlmUnavailableError('provider did not answer');
      },
    } as unknown as LlmService;
    let consumedAt: Date | undefined;
    let refundedAt: Date | undefined;
    const quota = {
      getQuota: () => ({ remaining: 5, limit: 5, allowed: true }),
      consume: (_userId: string, now?: Date) => {
        consumedAt = now;
        return { allowed: true, remaining: 4, limit: 5 };
      },
      refund: async (userId: string, now?: Date) => {
        refunds.push(userId);
        refundedAt = now;
      },
    } as unknown as CoachQuotaService;
    const fakeClient = {
      coachConversation: {
        findUnique: async () => null,
        create: async () => null,
        update: async () => null,
      },
      coachMessage: { create: async () => null },
      country: { findMany: async () => null },
      scholarship: { findMany: async () => null },
      userProfile: {
        findUnique: async () => ({
          aiConsentedAt: new Date(),
          birthDate: new Date('2000-01-01T00:00:00.000Z'),
          guardianConsentedAt: null,
        }),
      },
    };
    const prisma = {
      tryExecute: async (fn: (c: typeof fakeClient) => unknown) => fn(fakeClient),
    } as unknown as PrismaService;
    const service = new CoachService(llm, quota, prisma);
    const created = await service.createConversation('user-a', {});

    const events = await collect(
      service.streamReply({
        conversationId: created.conversationId,
        userId: 'user-a',
        message: 'Bonjour',
        profile: { preferredLanguage: 'fr' },
      }),
    );
    for (const message of await service.getMessages(created.conversationId, 'user-a')) {
      appended.push((message as { role: string }).role);
    }

    // Le coach demande au service IA de LEVER plutôt que de rendre sa phrase.
    expect(asked?.throwOnUnavailable).toBe(true);
    expect(events.map((e) => e.type)).toEqual(['error']);
    expect(refunds).toEqual(['user-a']);
    // Le remboursement vise la période du décompte, pas « maintenant » : un
    // remboursement tombé après minuit dimanche viserait la semaine suivante.
    expect(consumedAt).toBeInstanceOf(Date);
    expect(refundedAt).toBe(consumedAt);
    // Aucune « réponse » de panne dans l'historique : seulement le message
    // d'accueil, puis la question de l'élève.
    expect(appended).toEqual(['assistant', 'user']);
  });

  // Une réponse coupée en route a été LUE : la rembourser offrirait des
  // réponses gratuites tant que la panne dure.
  it('une réponse coupée après des jetons n’est pas remboursée', async () => {
    const refund = jest.fn();
    const llm = {
      async *streamText() {
        yield 'Voici le début ';
        throw new Error('flux coupé');
      },
    } as unknown as LlmService;
    const quota = {
      getQuota: () => ({ remaining: 5, limit: 5, allowed: true }),
      consume: () => ({ allowed: true, remaining: 4, limit: 5 }),
      refund,
    } as unknown as CoachQuotaService;
    const fakeClient = {
      coachConversation: {
        findUnique: async () => null,
        create: async () => null,
        update: async () => null,
      },
      coachMessage: { create: async () => null },
      country: { findMany: async () => null },
      scholarship: { findMany: async () => null },
      userProfile: {
        findUnique: async () => ({
          aiConsentedAt: new Date(),
          birthDate: new Date('2000-01-01T00:00:00.000Z'),
          guardianConsentedAt: null,
        }),
      },
    };
    const prisma = {
      tryExecute: async (fn: (c: typeof fakeClient) => unknown) => fn(fakeClient),
    } as unknown as PrismaService;
    const service = new CoachService(llm, quota, prisma);
    const created = await service.createConversation('user-a', {});

    const events = await collect(
      service.streamReply({
        conversationId: created.conversationId,
        userId: 'user-a',
        message: 'Bonjour',
        profile: { preferredLanguage: 'fr' },
      }),
    );

    expect(events.map((e) => e.type)).toEqual(['token', 'error']);
    expect(refund).not.toHaveBeenCalled();
  });

  it('une réponse réussie n’est pas remboursée', async () => {
    const service = makeService(new Date());
    const refund = jest.fn();
    (service as unknown as { quotaService: { refund: jest.Mock } }).quotaService.refund =
      refund;
    const created = await service.createConversation('user-a', {});

    await collect(
      service.streamReply({
        conversationId: created.conversationId,
        userId: 'user-a',
        message: 'Bonjour',
        profile: { preferredLanguage: 'fr' },
      }),
    );

    expect(refund).not.toHaveBeenCalled();
  });

  // ── Bodies malformés : ne doivent jamais faire tomber le process ──────────

  it('streams normally when targetCountryIds is a string instead of an array', async () => {
    const service = makeService(new Date());
    const created = await service.createConversation('user-a', {});
    const events = await collect(
      service.streamReply({
        conversationId: created.conversationId,
        userId: 'user-a',
        message: 'Bonjour',
        profile: { targetCountryIds: 'FR', preferredLanguage: 42 },
      }),
    );
    expect(events.some((e) => e.type === 'done')).toBe(true);
  });

  it('turns an unexpected internal failure into an error event', async () => {
    const service = makeService(new Date());
    const created = await service.createConversation('user-a', {});
    jest
      .spyOn(service as any, 'retrieveContext')
      .mockRejectedValue(new Error('boom'));
    const events = await collect(
      service.streamReply({
        conversationId: created.conversationId,
        userId: 'user-a',
        message: 'Bonjour',
        profile: {},
      }),
    );
    expect(events.at(-1)).toMatchObject({ type: 'error' });
    expect(JSON.stringify(events)).not.toContain('boom');
  });

  it('rejects an oversized message before reaching the LLM', async () => {
    const service = makeService(new Date());
    const created = await service.createConversation('user-a', {});
    const events = await collect(
      service.streamReply({
        conversationId: created.conversationId,
        userId: 'user-a',
        message: 'x'.repeat(COACH_MESSAGE_MAX_LENGTH + 1),
        profile: {},
      }),
    );
    expect(events).toEqual([
      expect.objectContaining({ type: 'error', code: 'invalid_message' }),
    ]);
  });

  // ── Guardian consent gate (minors) ─────────────────────────────────────────

  function birthDateYearsAgo(years: number): Date {
    const date = new Date();
    date.setFullYear(date.getFullYear() - years);
    return date;
  }

  it('blocks a minor without guardian consent (guardian_consent_required)', async () => {
    const service = makeService(new Date(), {
      birthDate: birthDateYearsAgo(15),
      guardianConsentedAt: null,
    });
    const created = await service.createConversation('user-a', {});
    const events = await collect(
      service.streamReply({
        conversationId: created.conversationId,
        userId: 'user-a',
        message: 'Bonjour',
        profile: { preferredLanguage: 'fr' },
      }),
    );
    expect(events).toHaveLength(1);
    expect(events[0]).toMatchObject({
      type: 'error',
      code: 'guardian_consent_required',
    });
    expect(events.some((e) => e.type === 'token')).toBe(false);
  });

  it('streams for a minor once guardian consent is recorded', async () => {
    const service = makeService(new Date(), {
      birthDate: birthDateYearsAgo(15),
      guardianConsentedAt: new Date(),
    });
    const created = await service.createConversation('user-a', {});
    const events = await collect(
      service.streamReply({
        conversationId: created.conversationId,
        userId: 'user-a',
        message: 'Bonjour',
        profile: { preferredLanguage: 'fr' },
      }),
    );
    expect(events.some((e) => e.type === 'token')).toBe(true);
    expect(events.some((e) => e.code === 'guardian_consent_required')).toBe(false);
  });

  it('does not require guardian consent for an adult', async () => {
    const service = makeService(new Date(), {
      birthDate: birthDateYearsAgo(25),
      guardianConsentedAt: null,
    });
    const created = await service.createConversation('user-a', {});
    const events = await collect(
      service.streamReply({
        conversationId: created.conversationId,
        userId: 'user-a',
        message: 'Bonjour',
        profile: { preferredLanguage: 'fr' },
      }),
    );
    expect(events.some((e) => e.type === 'token')).toBe(true);
    expect(events.some((e) => e.code === 'guardian_consent_required')).toBe(false);
  });

  it('fails closed when birthDate is unknown', async () => {
    const service = makeService(new Date(), {
      birthDate: null,
      guardianConsentedAt: null,
    });
    const created = await service.createConversation('user-a', {});
    const events = await collect(
      service.streamReply({
        conversationId: created.conversationId,
        userId: 'user-a',
        message: 'Bonjour',
        profile: { preferredLanguage: 'fr' },
      }),
    );
    expect(events).toHaveLength(1);
    expect(events[0]).toMatchObject({
      type: 'error',
      code: 'age_verification_required',
    });
    expect(events.some((e) => e.type === 'token')).toBe(false);
  });

  // ── Audit 22/11/2026, constats 14 et 15 ───────────────────────────────────

  // Le flux 200 se termine sans un seul jeton. Ce n'est pas une réponse : pas
  // de bulle vide enregistrée, événement d'erreur. Mais PAS de remboursement :
  // la requête a été facturée et l'élève peut provoquer une réponse vide
  // (revue du constat 16).
  it('une réponse vide n’est ni enregistrée ni remboursée', async () => {
    const service = makeService(new Date());
    const refund = jest.fn();
    const internals = service as unknown as {
      quotaService: { refund: jest.Mock };
      llmService: LlmService;
    };
    internals.quotaService.refund = refund;
    internals.llmService = {
      async *streamText() {
        yield '  ';
      },
    } as unknown as LlmService;
    const created = await service.createConversation('user-a', {});

    const events = await collect(
      service.streamReply({
        conversationId: created.conversationId,
        userId: 'user-a',
        message: 'Bonjour',
        profile: { preferredLanguage: 'fr' },
      }),
    );
    const roles = (await service.getMessages(created.conversationId, 'user-a')).map(
      (message) => (message as { role: string }).role,
    );

    expect(events.at(-1)).toMatchObject({ type: 'error' });
    expect(events.some((e) => e.type === 'done')).toBe(false);
    expect(refund).not.toHaveBeenCalled();
    // Accueil puis question de l'élève : aucune réponse vide.
    expect(roles).toEqual(['assistant', 'user']);
  });

  // L'élève ferme l'écran : Nest se désabonne, la requête au fournisseur doit
  // être annulée au lieu d'être lue (et payée) jusqu'au bout.
  it('le désabonnement du client annule la requête au fournisseur', async () => {
    const service = makeService(new Date());
    let received: AbortSignal | undefined;
    let firstToken!: () => void;
    const tokenSent = new Promise<void>((resolve) => (firstToken = resolve));
    (service as unknown as { llmService: LlmService }).llmService = {
      async *streamText(params: { signal?: AbortSignal }) {
        received = params.signal;
        yield 'Début';
        firstToken();
        await new Promise<void>((_resolve, reject) =>
          params.signal?.addEventListener('abort', () =>
            reject(new Error('aborted')),
          ),
        );
      },
    } as unknown as LlmService;
    const created = await service.createConversation('user-a', {});

    const subscription = service
      .streamReply({
        conversationId: created.conversationId,
        userId: 'user-a',
        message: 'Bonjour',
        profile: { preferredLanguage: 'fr' },
      })
      .subscribe();
    await tokenSent;
    expect(received?.aborted).toBe(false);
    subscription.unsubscribe();
    expect(received?.aborted).toBe(true);
  });

  // Revue du constat 16 : seul un échec NON facturé est remboursé.
  async function refundsFor(error: unknown): Promise<number> {
    const service = makeService(new Date());
    const refund = jest.fn();
    const internals = service as unknown as {
      quotaService: { refund: jest.Mock };
      llmService: LlmService;
    };
    internals.quotaService.refund = refund;
    internals.llmService = {
      async *streamText() {
        throw error;
      },
    } as unknown as LlmService;
    const created = await service.createConversation('user-a', {});
    const events = await collect(
      service.streamReply({
        conversationId: created.conversationId,
        userId: 'user-a',
        message: 'Bonjour',
        profile: { preferredLanguage: 'fr' },
      }),
    );
    expect(events.map((e) => e.type)).toEqual(['error']);
    return refund.mock.calls.length;
  }

  it('rembourse une panne avant toute réponse du fournisseur', async () => {
    expect(await refundsFor(new LlmUnavailableError('connexion refusée'))).toBe(1);
  });

  it('ne rembourse pas un flux accepté (200) puis coupé avant le premier jeton', async () => {
    expect(
      await refundsFor(new LlmUnavailableError('délai', { billed: true })),
    ).toBe(0);
  });

  it('ne rembourse pas une erreur inattendue', async () => {
    expect(await refundsFor(new Error('bug'))).toBe(0);
  });
});
