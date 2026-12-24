import { Logger } from '@nestjs/common';

import {
  CampaignMailService,
  MAIL_REQUEST_TIMEOUT_MS,
} from './campaign-mail.service';

describe('CampaignMailService', () => {
  const previousKey = process.env.RESEND_API_KEY;
  const previousFetch = global.fetch;

  afterEach(() => {
    if (previousKey === undefined) {
      delete process.env.RESEND_API_KEY;
    } else {
      process.env.RESEND_API_KEY = previousKey;
    }
    global.fetch = previousFetch;
  });

  it('is disabled and returns false without RESEND_API_KEY', async () => {
    delete process.env.RESEND_API_KEY;
    const fetchSpy = jest.fn();
    global.fetch = fetchSpy as unknown as typeof fetch;

    const service = new CampaignMailService();
    expect(service.isEnabled).toBe(false);
    await expect(service.send('a@b.com', 'Sujet', 'Corps')).resolves.toBe(false);
    expect(fetchSpy).not.toHaveBeenCalled();
  });

  it('posts to Resend and returns true on success', async () => {
    process.env.RESEND_API_KEY = 'test-key';
    const fetchSpy = jest.fn().mockResolvedValue({ ok: true });
    global.fetch = fetchSpy as unknown as typeof fetch;

    const service = new CampaignMailService();
    expect(service.isEnabled).toBe(true);
    await expect(service.send('a@b.com', 'Sujet', 'Corps')).resolves.toBe(true);

    expect(fetchSpy).toHaveBeenCalledWith(
      'https://api.resend.com/emails',
      expect.objectContaining({
        method: 'POST',
        headers: expect.objectContaining({
          Authorization: 'Bearer test-key',
        }),
      }),
    );
    const body = JSON.parse(
      (fetchSpy.mock.calls[0][1] as { body: string }).body,
    ) as Record<string, unknown>;
    expect(body.to).toEqual(['a@b.com']);
    expect(body.subject).toBe('Sujet');
    expect(body.text).toBe('Corps');
  });

  it('returns false on a non-ok Resend response', async () => {
    process.env.RESEND_API_KEY = 'test-key';
    global.fetch = jest.fn().mockResolvedValue({
      ok: false,
      status: 422,
      text: async () => 'invalid recipient',
    }) as unknown as typeof fetch;

    const service = new CampaignMailService();
    await expect(service.send('a@b.com', 'Sujet', 'Corps')).resolves.toBe(false);
  });

  it('abandonne un fournisseur muet au lieu d’attendre sans fin', async () => {
    process.env.RESEND_API_KEY = 'test-key';
    const timeout = jest
      .spyOn(AbortSignal, 'timeout')
      .mockReturnValue(AbortSignal.abort());
    global.fetch = jest.fn(
      (_url: string, init?: { signal?: AbortSignal }) =>
        new Promise((_resolve, reject) => {
          if (init?.signal?.aborted) reject(new Error('aborted'));
        }),
    ) as unknown as typeof fetch;

    await expect(
      new CampaignMailService().send('student@example.test', 'S', 'T'),
    ).resolves.toBe(false);
    expect(timeout).toHaveBeenCalledWith(MAIL_REQUEST_TIMEOUT_MS);
    timeout.mockRestore();
  });

  it('écrit la raison du refus au journal, sans adresse e-mail', async () => {
    process.env.RESEND_API_KEY = 'test-key';
    const error = jest.spyOn(Logger.prototype, 'error').mockImplementation();
    global.fetch = jest.fn().mockResolvedValue({
      ok: false,
      status: 422,
      text: async () =>
        JSON.stringify({
          name: 'validation_error',
          message: 'Invalid `to` field: eleve@example.test',
        }),
    }) as unknown as typeof fetch;

    await new CampaignMailService().send('eleve@example.test', 'S', 'T');

    const line = String(error.mock.calls[0]?.[0]);
    error.mockRestore();
    expect(line).toContain('422');
    expect(line).toContain('validation_error');
    expect(line).not.toContain('eleve@example.test');
  });

  // Docker Compose transmet une variable absente comme une chaîne VIDE. Le
  // repli par `??` la gardait : l'expéditeur partait vide et Resend refusait
  // chaque e-mail (422). Les 162 alertes « nouveau dossier » du 13 au
  // 24/12/2026 ne sont jamais arrivées.
  describe('expéditeur', () => {
    const names = ['KPB_CAMPAIGN_MAIL_FROM', 'KPB_MAGIC_LINK_FROM'] as const;
    const saved = names.map((name) => [name, process.env[name]] as const);

    afterEach(() => {
      for (const [name, value] of saved) {
        if (value === undefined) delete process.env[name];
        else process.env[name] = value;
      }
    });

    async function sender(campaign: string, magicLink: string) {
      process.env.RESEND_API_KEY = 'test-key';
      process.env.KPB_CAMPAIGN_MAIL_FROM = campaign;
      process.env.KPB_MAGIC_LINK_FROM = magicLink;
      const fetchSpy = jest.fn().mockResolvedValue({ ok: true });
      global.fetch = fetchSpy as unknown as typeof fetch;
      await new CampaignMailService().send('a@b.com', 'Sujet', 'Corps');
      const init = fetchSpy.mock.calls[0][1] as { body: string };
      return (JSON.parse(init.body) as { from: string }).from;
    }

    it('prend la première variable renseignée', async () => {
      expect(await sender('A <a@example.test>', 'B <b@example.test>')).toBe(
        'A <a@example.test>',
      );
      expect(await sender('', 'B <b@example.test>')).toBe('B <b@example.test>');
    });

    it('rien de réglé : une adresse du domaine vérifié chez Resend', async () => {
      expect(await sender('', ' ')).toBe(
        'KPB Education <no-reply@kpbeducation.com>',
      );
    });
  });

  it('returns false when the request itself throws', async () => {
    process.env.RESEND_API_KEY = 'test-key';
    global.fetch = jest
      .fn()
      .mockRejectedValue(new Error('network down')) as unknown as typeof fetch;

    const service = new CampaignMailService();
    await expect(service.send('a@b.com', 'Sujet', 'Corps')).resolves.toBe(false);
  });
});
