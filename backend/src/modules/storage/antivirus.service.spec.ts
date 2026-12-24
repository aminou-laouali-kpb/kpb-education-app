import {
  Logger,
  ServiceUnavailableException,
  UnprocessableEntityException,
} from '@nestjs/common';
import { createServer, Socket, type AddressInfo } from 'node:net';

import {
  AntivirusService,
  AntivirusUnavailableError,
  InfectedFileError,
  parseClamdResponse,
} from './antivirus.service';

describe('parseClamdResponse', () => {
  it('parses a clean verdict', () => {
    expect(parseClamdResponse('stream: OK\0')).toEqual({
      ok: true,
      infected: false,
    });
  });

  it('parses an infected verdict with its signature', () => {
    expect(
      parseClamdResponse('stream: Eicar-Test-Signature FOUND\0'),
    ).toEqual({ ok: false, infected: true, signature: 'Eicar-Test-Signature' });
  });

  it('treats an ERROR response as not-ok and not-infected', () => {
    expect(parseClamdResponse('INSTREAM size limit exceeded. ERROR')).toEqual({
      ok: false,
      infected: false,
    });
  });
});

describe('AntivirusService', () => {
  const previousEnv = {
    CLAMAV_HOST: process.env.CLAMAV_HOST,
    CLAMAV_PORT: process.env.CLAMAV_PORT,
  };

  afterEach(() => {
    for (const [key, value] of Object.entries(previousEnv)) {
      if (value === undefined) {
        delete process.env[key];
      } else {
        process.env[key] = value;
      }
    }
    jest.restoreAllMocks();
  });

  function makeEnabledService(): AntivirusService {
    process.env.CLAMAV_HOST = 'clamav';
    return new AntivirusService();
  }

  it('is a no-op when CLAMAV_HOST is unset', async () => {
    delete process.env.CLAMAV_HOST;
    const service = new AntivirusService();
    expect(service.isEnabled).toBe(false);
    // No socket is opened: instream would reject immediately if called.
    await expect(
      service.assertClean(Buffer.from('anything'), 'doc.pdf'),
    ).resolves.toBeUndefined();
  });

  it('passes a clean file through', async () => {
    const service = makeEnabledService();
    jest
      .spyOn(
        service as unknown as { instream: (b: Buffer) => Promise<string> },
        'instream',
      )
      .mockResolvedValue('stream: OK\0');
    await expect(
      service.assertClean(Buffer.from('clean'), 'doc.pdf'),
    ).resolves.toBeUndefined();
  });

  it('rejects an infected file with 422', async () => {
    const service = makeEnabledService();
    jest
      .spyOn(
        service as unknown as { instream: (b: Buffer) => Promise<string> },
        'instream',
      )
      .mockResolvedValue('stream: Eicar-Test-Signature FOUND\0');
    await expect(
      service.assertClean(Buffer.from('evil'), 'doc.pdf'),
    ).rejects.toBeInstanceOf(UnprocessableEntityException);
    // Typed so a caller can say "this file is infected" rather than a catch-all.
    await expect(
      service.assertClean(Buffer.from('evil'), 'doc.pdf'),
    ).rejects.toBeInstanceOf(InfectedFileError);
  });

  it('fails closed with 503 when the scanner is unreachable', async () => {
    const service = makeEnabledService();
    jest
      .spyOn(
        service as unknown as { instream: (b: Buffer) => Promise<string> },
        'instream',
      )
      .mockRejectedValue(new Error('ECONNREFUSED'));
    await expect(
      service.assertClean(Buffer.from('anything'), 'doc.pdf'),
    ).rejects.toBeInstanceOf(ServiceUnavailableException);
    // A distinct type from InfectedFileError: "no verdict" is our problem, not
    // the student's, and the two must never be reported with one message.
    await expect(
      service.assertClean(Buffer.from('anything'), 'doc.pdf'),
    ).rejects.toBeInstanceOf(AntivirusUnavailableError);
    await expect(
      service.assertClean(Buffer.from('anything'), 'doc.pdf'),
    ).rejects.not.toBeInstanceOf(InfectedFileError);
  });

  it('fails closed with 503 on a clamd ERROR response', async () => {
    const service = makeEnabledService();
    jest
      .spyOn(
        service as unknown as { instream: (b: Buffer) => Promise<string> },
        'instream',
      )
      .mockResolvedValue('INSTREAM size limit exceeded. ERROR\0');
    await expect(
      service.assertClean(Buffer.from('big'), 'doc.pdf'),
    ).rejects.toBeInstanceOf(ServiceUnavailableException);
  });
});

describe('AntivirusService.selfTest', () => {
  const previous = process.env.CLAMAV_HOST;
  afterEach(() => {
    if (previous === undefined) delete process.env.CLAMAV_HOST;
    else process.env.CLAMAV_HOST = previous;
    jest.restoreAllMocks();
  });

  /** Construit un service configuré, avec `assertClean` remplacé. */
  function withVerdict(impl: () => Promise<void>) {
    process.env.CLAMAV_HOST = 'clamav';
    const service = new AntivirusService();
    jest.spyOn(service, 'assertClean').mockImplementation(impl);
    return service;
  }

  // Le seul résultat qui prouve que la chaîne complète fonctionne : la
  // connexion, le protocole INSTREAM, la base chargée, et l'analyse du verdict.
  it('rend true quand EICAR est DÉTECTÉ', async () => {
    const service = withVerdict(() => {
      throw new InfectedFileError('infected');
    });
    await expect(service.selfTest()).resolves.toBe(true);
  });

  // Un daemon qui répond mais ne détecte pas EICAR laisserait passer un vrai
  // fichier infecté. Ce n'est pas « sain » — c'est une panne silencieuse, et
  // c'est précisément ce qu'un PING n'aurait jamais vu.
  it('rend false quand EICAR est déclaré PROPRE', async () => {
    const service = withVerdict(async () => {});
    await expect(service.selfTest()).resolves.toBe(false);
  });

  it('rend false quand le scanner ne rend aucun verdict', async () => {
    const service = withVerdict(() => {
      throw new AntivirusUnavailableError('down');
    });
    await expect(service.selfTest()).resolves.toBe(false);
  });

  // Sans hôte configuré il n'y a rien à sonder — et surtout rien à alarmer.
  it('rend false, sans rien sonder, quand CLAMAV_HOST est vide', async () => {
    delete process.env.CLAMAV_HOST;
    const service = new AntivirusService();
    const spy = jest.spyOn(service, 'assertClean');
    await expect(service.selfTest()).resolves.toBe(false);
    expect(spy).not.toHaveBeenCalled();
  });

  // Une sonde de santé ne doit jamais faire tomber la route qui l'appelle.
  it('ne laisse échapper aucune exception inattendue', async () => {
    const service = withVerdict(() => {
      throw new TypeError('socket explosé');
    });
    await expect(service.selfTest()).resolves.toBe(false);
  });
});

describe('AntivirusService face à un vrai port clamd', () => {
  const names = ['CLAMAV_HOST', 'CLAMAV_PORT', 'CLAMAV_TIMEOUT_MS'] as const;
  const saved = names.map((name) => [name, process.env[name]] as const);

  afterEach(() => {
    for (const [name, value] of saved) {
      if (value === undefined) delete process.env[name];
      else process.env[name] = value;
    }
    jest.restoreAllMocks();
  });

  /** Un clamd local qui rend toujours [verdict]. */
  async function withClamd(
    verdict: string,
    run: (service: AntivirusService) => Promise<void>,
  ) {
    const server = createServer((socket) => {
      socket.on('error', () => undefined);
      socket.once('data', () => socket.write(`${verdict}\0`));
    });
    await new Promise<void>((done) => server.listen(0, '127.0.0.1', done));
    process.env.CLAMAV_HOST = '127.0.0.1';
    process.env.CLAMAV_PORT = String((server.address() as AddressInfo).port);
    try {
      await run(new AntivirusService());
    } finally {
      await new Promise((done) => server.close(done));
    }
  }

  // Compose transmet `CLAMAV_TIMEOUT_MS` absent comme une chaîne vide, et
  // `Number('')` vaut 0 : en production, l'analyse n'avait AUCUN délai.
  it('variable vide : garde les 30 s prévues', async () => {
    process.env.CLAMAV_TIMEOUT_MS = '';
    const setTimeoutSpy = jest.spyOn(Socket.prototype, 'setTimeout');
    await withClamd('stream: OK', (service) =>
      service.assertClean(Buffer.from('x'), 'doc.pdf'),
    );
    expect(setTimeoutSpy.mock.calls.map(([ms]) => ms)).toContain(30_000);
  });

  // L'autotest envoie un faux virus : son rejet se lisait au journal comme un
  // fichier d'élève infecté.
  it('l’autotest réussi ne signale aucun fichier rejeté', async () => {
    const warn = jest.spyOn(Logger.prototype, 'warn').mockImplementation();
    await withClamd('stream: Eicar-Test-Signature FOUND', async (service) => {
      expect(await service.selfTest()).toBe(true);
      expect(warn).not.toHaveBeenCalled();

      await expect(
        service.assertClean(Buffer.from('x'), 'doc.pdf'),
      ).rejects.toBeInstanceOf(InfectedFileError);
      expect(warn).toHaveBeenCalledTimes(1);
    });
  });
});
