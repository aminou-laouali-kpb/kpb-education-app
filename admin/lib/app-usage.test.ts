import { readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';

import { visibleNavHrefs } from '../components/dashboard-shell';
import { InternalRole } from './admin-capabilities';
import { type AppUsage, countryRows, featureRows, versionRows } from './app-usage';

const usage: AppUsage = {
  allProfiles: 100,
  active: { day: 2, week: 10, month: 40 },
  newProfiles: { week: 1, month: 5 },
  byCountry: [
    { country: 'Niger', count: 20 },
    { country: null, count: 5 },
  ],
  otherCountries: 15,
  features: [{ feature: 'aiChat', count: 10 }],
};

describe('page Utilisation', () => {
  it('rapporte chaque fonction aux comptes actifs du mois', () => {
    expect(featureRows(usage, (key) => key)).toEqual([
      { label: 'aiChat', count: 10, share: 0.25 },
    ]);
  });

  it('nomme le pays inconnu et regroupe les autres', () => {
    const rows = countryRows(usage, { unknown: '?', others: 'Autres' });
    expect(rows.map((row) => row.label)).toEqual(['Niger', '?', 'Autres']);
    expect(rows.reduce((sum, row) => sum + row.share, 0)).toBe(1);
  });

  it('garde les versions inconnues, sans diviser par zéro', () => {
    expect(
      versionRows(
        {
          activeProfiles: 0,
          byVersion: [],
          unknownVersion: { count: 0, share: 0 },
          neverSeen: { count: 0, share: 0 },
        },
        '?',
      ),
    ).toEqual([]);
  });

  it('le menu suit exactement les rôles du contrôleur', () => {
    const source = readFileSync(
      join(__dirname, '../../backend/src/modules/app-builds/admin-usage.controller.ts'),
      'utf8',
    );
    const block = /@Roles\(([^)]*)\)\s*export class/.exec(source)?.[1] ?? '';
    const backend = [...block.matchAll(/InternalRole\.(\w+)/g)].map(
      ([, name]) => InternalRole[name as keyof typeof InternalRole],
    );
    expect(backend.length).toBeGreaterThan(0);
    const menu = Object.values(InternalRole).filter((role) =>
      visibleNavHrefs(role).includes('/utilisation'),
    );
    expect(menu.sort()).toEqual(backend.sort());
  });
});
