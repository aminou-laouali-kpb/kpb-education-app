import { Reflector } from '@nestjs/core';
import { PATH_METADATA } from '@nestjs/common/constants';

import { AppModule } from '../../app.module';
import { ROLES_KEY } from '../../common/decorators/roles.decorator';
import { AdminAuthGuard } from '../../common/guards/admin-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { AdminDashboardController } from '../admin-dashboard/admin-dashboard.controller';
import { PrismaService } from '../prisma/prisma.service';
import { AdminUsageController } from './admin-usage.controller';
import { AdminUsageService, USAGE_TOP_COUNTRIES } from './admin-usage.service';

const NOW = new Date('2026-12-28T12:00:00.000Z');
const daysAgo = (days: number) => new Date(NOW.getTime() - days * 86_400_000);

function makeService(
  countries: { countryOfResidence: string; _count: { _all: number } }[],
) {
  const count = jest.fn(
    (args?: { where: Record<string, { gte: Date }> }) => {
      if (!args) return Promise.resolve(1000);
      const [[field, { gte }]] = Object.entries(args.where);
      const days = (NOW.getTime() - gte.getTime()) / 86_400_000;
      return Promise.resolve(field === 'createdAt' ? days : days * 10);
    },
  );
  const people = (n: number) =>
    jest.fn((_args: unknown) =>
      Promise.resolve(Array.from({ length: n }, (_, i) => ({ userId: `u${i}` }))),
    );
  const client = {
    userProfile: { count, groupBy: jest.fn(() => Promise.resolve(countries)) },
    savedItem: { groupBy: people(3) },
    case: { groupBy: people(5) },
    coachConversation: { groupBy: people(9) },
    orientationSession: { groupBy: people(1) },
  };
  const prisma = {
    isEnabled: true,
    execute: (operation: (c: typeof client) => Promise<unknown>) =>
      operation(client),
  } as unknown as PrismaService;
  return { service: new AdminUsageService(prisma), client };
}

const country = (countryOfResidence: string, n: number) => ({
  countryOfResidence,
  _count: { _all: n },
});

describe('AdminUsageService', () => {
  it('compte les actifs et les nouveaux comptes sur leurs fenêtres', async () => {
    const { service, client } = makeService([]);
    const usage = await service.getUsage(NOW);
    expect(usage.active).toEqual({ day: 10, week: 70, month: 300 });
    expect(usage.newProfiles).toEqual({ week: 7, month: 30 });
    expect(usage.allProfiles).toBe(1000);
    expect(client.coachConversation.groupBy).toHaveBeenCalledWith({
      by: ['userId'],
      where: {
        messages: { some: { role: 'user', createdAt: { gte: daysAgo(30) } } },
      },
    });
  });

  it('range les fonctions de la plus à la moins utilisée', async () => {
    const usage = await makeService([]).service.getUsage(NOW);
    expect(usage.features.slice(0, 2)).toEqual([
      { feature: 'aiChat', count: 9 },
      { feature: 'case', count: 5 },
    ]);
  });

  it('réunit les écritures d’un même pays et regroupe la fin de liste', async () => {
    const many = Array.from({ length: USAGE_TOP_COUNTRIES }, (_, i) =>
      country(`Pays ${i}`, 10),
    );
    const { service } = makeService([
      country('Niger', 40),
      country('niger ', 2),
      ...many,
      country('  ', 1),
    ]);
    const usage = await service.getUsage(NOW);
    expect(usage.byCountry[0]).toEqual({ country: 'Niger', count: 42 });
    expect(usage.byCountry).toHaveLength(USAGE_TOP_COUNTRIES);
    expect(usage.otherCountries).toBe(11);
  });

  it('ne rend que des comptages : ni identifiant, ni nom, ni visite', async () => {
    const { service } = makeService([country('Niger', 1)]);
    expect(JSON.stringify(await service.getUsage(NOW))).not.toMatch(
      /"id"|userId|email|fullName|lastAppSeenAt/,
    );
  });

  it('sans base : une erreur, pas des zéros', async () => {
    const service = new AdminUsageService({
      isEnabled: false,
    } as unknown as PrismaService);
    await expect(service.getUsage(NOW)).rejects.toThrow('Database');
  });
});

describe('AdminUsageController — périmètre', () => {
  it('session d’administration, mêmes rôles que le tableau de bord', () => {
    const reflector = new Reflector();
    expect(Reflect.getMetadata(PATH_METADATA, AdminUsageController)).toBe(
      'admin/usage',
    );
    expect(Reflect.getMetadata('__guards__', AdminUsageController)).toEqual([
      AdminAuthGuard,
      RolesGuard,
    ]);
    const roles = reflector.get<string[]>(ROLES_KEY, AdminUsageController);
    const dashboard = reflector.get<string[]>(ROLES_KEY, AdminDashboardController);
    expect([...roles].sort()).toEqual([...dashboard].sort());
    expect(Reflect.getMetadata('controllers', AppModule)).toContain(
      AdminUsageController,
    );
  });
});
