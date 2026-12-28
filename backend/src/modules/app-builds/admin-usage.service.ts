import { Injectable, ServiceUnavailableException } from '@nestjs/common';

import { PrismaService } from '../prisma/prisma.service';

const DAY_MS = 24 * 60 * 60 * 1000;

/** Fenêtre des répartitions (pays, fonctions). */
export const USAGE_WINDOW_DAYS = 30;

/** Au-delà, les pays sont regroupés dans `otherCountries`. */
export const USAGE_TOP_COUNTRIES = 12;

export type UsageFeature =
  | 'followedScholarship'
  | 'savedOther'
  | 'case'
  | 'aiChat'
  | 'orientation';

export interface AppUsage {
  windowDays: number;
  generatedAt: string;
  allProfiles: number;
  /** Comptes vus dans l'app sur 1, 7 et 30 jours glissants. */
  active: { day: number; week: number; month: number };
  /** Comptes créés sur 7 et 30 jours glissants. */
  newProfiles: { week: number; month: number };
  /** Comptes actifs du mois par pays de résidence, du plus au moins nombreux. */
  byCountry: { country: string | null; count: number }[];
  otherCountries: number;
  /** Comptes DISTINCTS ayant utilisé la fonction au moins une fois ce mois-ci. */
  features: { feature: UsageFeature; count: number }[];
}

/**
 * Utilisation de l'app, pour la page « Utilisation » de l'admin.
 *
 * Que des comptages : ni identifiant, ni nom, ni date par compte. La dernière
 * visite d'une personne n'est montrée nulle part (voir `lastAppSeenAt` dans le
 * schéma). Les visiteurs sans compte ne sont pas dans la base : ils ne
 * figurent donc pas ici.
 */
@Injectable()
export class AdminUsageService {
  constructor(private readonly prismaService: PrismaService) {}

  async getUsage(now: Date = new Date()): Promise<AppUsage> {
    // Pas de zéros de repli : « 0 compte actif » se lirait comme une mesure.
    if (!this.prismaService.isEnabled) {
      throw new ServiceUnavailableException(
        'Database is not configured. Set DATABASE_URL.',
      );
    }
    const since = (days: number) => ({
      gte: new Date(now.getTime() - days * DAY_MS),
    });
    const month = since(USAGE_WINDOW_DAYS);

    const rows = await this.prismaService.execute(async (prisma) => {
      const [allProfiles, day, week, activeMonth, newWeek, newMonth, countries] =
        await Promise.all([
          prisma.userProfile.count(),
          prisma.userProfile.count({ where: { lastAppSeenAt: since(1) } }),
          prisma.userProfile.count({ where: { lastAppSeenAt: since(7) } }),
          prisma.userProfile.count({ where: { lastAppSeenAt: month } }),
          prisma.userProfile.count({ where: { createdAt: since(7) } }),
          prisma.userProfile.count({ where: { createdAt: month } }),
          prisma.userProfile.groupBy({
            by: ['countryOfResidence'],
            where: { lastAppSeenAt: month },
            _count: { _all: true },
          }),
        ]);
      // `groupBy` sur le compte = une ligne par personne, quel que soit le
      // nombre de fois où elle a utilisé la fonction.
      const [follows, saves, cases, chats, orientations] = await Promise.all([
        prisma.savedItem.groupBy({
          by: ['userId'],
          where: { itemType: 'scholarship', createdAt: month },
        }),
        prisma.savedItem.groupBy({
          by: ['userId'],
          where: { itemType: { not: 'scholarship' }, createdAt: month },
        }),
        prisma.case.groupBy({ by: ['userId'], where: { createdAt: month } }),
        prisma.coachConversation.groupBy({
          by: ['userId'],
          where: { messages: { some: { role: 'user', createdAt: month } } },
        }),
        prisma.orientationSession.groupBy({
          by: ['userId'],
          where: { userId: { not: null }, completedAt: month },
        }),
      ]);
      return {
        allProfiles,
        active: { day, week, month: activeMonth },
        newProfiles: { week: newWeek, month: newMonth },
        countries,
        features: {
          followedScholarship: follows.length,
          savedOther: saves.length,
          case: cases.length,
          aiChat: chats.length,
          orientation: orientations.length,
        } satisfies Record<UsageFeature, number>,
      };
    });
    if (!rows) {
      throw new ServiceUnavailableException('Failed to read app usage.');
    }

    // « Niger » et « niger  » sont un seul pays ; une case vide est `null`.
    const byKey = new Map<string, { country: string | null; count: number }>();
    for (const group of rows.countries) {
      const country = group.countryOfResidence?.trim() || null;
      const key = country?.toLocaleLowerCase('fr') ?? '';
      const known = byKey.get(key);
      if (known) known.count += group._count._all;
      else byKey.set(key, { country, count: group._count._all });
    }
    const sorted = [...byKey.values()].sort((a, b) => b.count - a.count);

    return {
      windowDays: USAGE_WINDOW_DAYS,
      generatedAt: now.toISOString(),
      allProfiles: rows.allProfiles,
      active: rows.active,
      newProfiles: rows.newProfiles,
      byCountry: sorted.slice(0, USAGE_TOP_COUNTRIES),
      otherCountries: sorted
        .slice(USAGE_TOP_COUNTRIES)
        .reduce((sum, row) => sum + row.count, 0),
      features: (Object.entries(rows.features) as [UsageFeature, number][])
        .map(([feature, count]) => ({ feature, count }))
        .sort((a, b) => b.count - a.count),
    };
  }
}
