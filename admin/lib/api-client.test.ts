import { afterEach, describe, expect, it, vi } from 'vitest';

import { apiFetch } from './api-client';

describe('apiFetch', () => {
  afterEach(() => {
    vi.unstubAllGlobals();
  });

  it('forwards additive request headers and the abort signal', async () => {
    const fetchMock = vi.fn().mockResolvedValue({
      ok: true,
      status: 204,
      text: vi.fn(),
    });
    vi.stubGlobal('fetch', fetchMock);
    const controller = new AbortController();

    await apiFetch('/admin/competition-readiness/pilots', {
      method: 'POST',
      body: { code: 'pilot-ne-2026' },
      headers: { 'Idempotency-Key': 'pilot-create-1' },
      signal: controller.signal,
    });

    expect(fetchMock).toHaveBeenCalledWith(
      'http://127.0.0.1:4000/api/admin/competition-readiness/pilots',
      {
        method: 'POST',
        cache: 'no-store',
        credentials: 'include',
        headers: {
          'Content-Type': 'application/json',
          'Idempotency-Key': 'pilot-create-1',
        },
        signal: controller.signal,
        body: JSON.stringify({ code: 'pilot-ne-2026' }),
      },
    );
  });
});

describe('readableErrorText', () => {
  it('extracts a Nest message instead of showing raw JSON', async () => {
    const { readableErrorText } = await import('./api-client');
    expect(readableErrorText('{"message":"Case not found.","statusCode":404}', 404)).toBe(
      'Case not found.',
    );
    expect(
      readableErrorText('{"message":["name must be a string","x too long"]}', 400),
    ).toBe('name must be a string x too long');
    expect(readableErrorText('Bad Gateway', 502)).toBe('Bad Gateway');
    expect(readableErrorText('', 500)).toBe('Request failed with status 500');
  });
});

describe('session expirée au bout d’une heure', () => {
  const reply = (status: number, body: unknown = {}) => ({
    ok: status < 400,
    status,
    text: async () => JSON.stringify(body),
  });
  const REFRESH = 'http://127.0.0.1:4000/api/auth/admin/refresh';
  let assign: ReturnType<typeof vi.fn>;

  function stub(handler: (url: string, init: RequestInit) => unknown) {
    assign = vi.fn();
    vi.stubGlobal('window', { location: { pathname: '/cases', assign } });
    const fetchMock = vi.fn(async (url: string, init: RequestInit) => handler(url, init));
    vi.stubGlobal('fetch', fetchMock);
    return fetchMock;
  }
  const refreshes = (mock: ReturnType<typeof stub>) =>
    mock.mock.calls.filter(([url]) => url === REFRESH).length;

  afterEach(() => vi.unstubAllGlobals());

  it('renouvelle la session et rejoue l’écriture, sans perdre la saisie', async () => {
    let fresh = false;
    const mock = stub((url) => {
      if (url === REFRESH) {
        fresh = true;
        return reply(200);
      }
      return fresh ? reply(200, { saved: true }) : reply(401);
    });

    await expect(
      apiFetch('/admin/cases/1/internal-notes', { method: 'POST', body: { body: 'Note' } }),
    ).resolves.toEqual({ saved: true });

    expect(refreshes(mock)).toBe(1);
    const last = mock.mock.calls.at(-1)!;
    expect(last[1].body).toBe(JSON.stringify({ body: 'Note' }));
    expect(assign).not.toHaveBeenCalled();
  });

  it('plusieurs requêtes ensemble : un seul renouvellement', async () => {
    let fresh = false;
    const mock = stub(async (url) => {
      if (url === REFRESH) {
        await new Promise((resolve) => setTimeout(resolve, 5));
        fresh = true;
        return reply(200);
      }
      return fresh ? reply(200, 1) : reply(401);
    });
    await Promise.all([apiFetch('/a'), apiFetch('/b'), apiFetch('/c')]);
    expect(refreshes(mock)).toBe(1);
  });

  it('plus de session du tout : retour à la connexion, sans boucle', async () => {
    const mock = stub(() => reply(401));
    await expect(apiFetch('/admin/cases')).rejects.toMatchObject({ status: 401 });
    expect(mock).toHaveBeenCalledTimes(2);
    expect(assign).toHaveBeenCalledWith('/login?expired=1');
  });

  it('un 401 après renouvellement ne relance pas un second renouvellement', async () => {
    const mock = stub((url) => (url === REFRESH ? reply(200) : reply(401)));
    await expect(apiFetch('/admin/cases')).rejects.toMatchObject({ status: 401 });
    expect(refreshes(mock)).toBe(1);
  });

  it('serveur injoignable pendant le renouvellement : on reste sur la page', async () => {
    stub((url) => {
      if (url === REFRESH) throw new TypeError('Failed to fetch');
      return reply(401);
    });
    await expect(apiFetch('/admin/cases')).rejects.toMatchObject({ status: 503 });
    expect(assign).not.toHaveBeenCalled();
  });

  it('un mauvais mot de passe reste un mauvais mot de passe', async () => {
    const mock = stub(() => reply(401, { message: 'Invalid credentials.' }));
    await expect(apiFetch('/auth/admin/login', { method: 'POST' })).rejects.toThrow('Invalid credentials.');
    expect(refreshes(mock)).toBe(0);
  });
});
