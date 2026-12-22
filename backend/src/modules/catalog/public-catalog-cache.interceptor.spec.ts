import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';

import { CatalogController } from './catalog.controller';
import { catalogUnavailable } from './catalog-degraded-mode';
import { CatalogService } from './catalog.service';
import { PUBLIC_CATALOG_CACHE_CONTROL } from './public-catalog-cache.interceptor';

const ROUTES = [
  '/catalog/fields',
  '/catalog/countries',
  '/catalog/institutions',
  '/catalog/programs',
  '/catalog/scholarships',
];

describe('catalogue public : ce qu’un CDN a le droit de garder', () => {
  let app: INestApplication;
  let base: string;
  let answer: () => unknown;

  beforeAll(async () => {
    const reply = async () => answer();
    const moduleRef = await Test.createTestingModule({
      controllers: [CatalogController],
      providers: [
        {
          provide: CatalogService,
          useValue: {
            getFields: reply,
            getCountries: reply,
            getInstitutions: reply,
            getPrograms: reply,
            getScholarships: reply,
          },
        },
      ],
    }).compile();
    app = moduleRef.createNestApplication();
    await app.listen(0, '127.0.0.1');
    base = await app.getUrl();
  });

  afterAll(() => app.close());

  it.each(ROUTES)('%s venant de la base : partageable', async (route) => {
    answer = () => ({ items: [], source: 'database' });
    const response = await fetch(`${base}${route}`);
    expect(response.status).toBe(200);
    expect(response.headers.get('cache-control')).toBe(
      PUBLIC_CATALOG_CACHE_CONTROL,
    );
  });

  it('le secours en cas de coupure n’est pas annulé par une autre directive', () => {
    // Cloudflare ignore `stale-if-error` dès que l'une d'elles est présente.
    expect(PUBLIC_CATALOG_CACHE_CONTROL).toContain('stale-if-error=86400');
    expect(PUBLIC_CATALOG_CACHE_CONTROL).not.toMatch(
      /s-maxage|must-revalidate|proxy-revalidate|no-cache|no-store/,
    );
  });

  it('une panne n’est jamais gardée', async () => {
    answer = () => {
      throw catalogUnavailable('programs');
    };
    const response = await fetch(`${base}/catalog/programs`);
    expect(response.status).toBe(503);
    expect(response.headers.get('cache-control') ?? '').not.toContain('public');
  });

  it('des données de démonstration non plus', async () => {
    answer = () => ({ items: [], source: 'mock' });
    const response = await fetch(`${base}/catalog/fields`);
    expect(response.headers.get('cache-control')).toBe('private, no-store');
  });

  it('l’administration (navigateur, `Origin`) lit toujours la base', async () => {
    answer = () => ({ items: [], source: 'database' });
    const response = await fetch(`${base}/catalog/programs`, {
      headers: { Origin: 'https://admin.example.test' },
    });
    expect(response.headers.get('cache-control')).toBe('private, no-store');
  });
});
