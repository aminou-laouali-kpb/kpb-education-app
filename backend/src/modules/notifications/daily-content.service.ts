// ─────────────────────────────────────────────────
// « Le rendez-vous du jour » — une notification par jour, au thème tournant.
//
// Jour après jour : une bourse, une destination, un parcours (vidéo ou récit
// écrit), puis on recommence. Chaque élève la reçoit à
// `KPB_DAILY_CONTENT_HOUR` (18 h par défaut), heure LOCALE. Un thème vide ce
// jour-là (aucune bourse ouverte, par exemple) cède sa place au suivant.
//
// Passe par `NotificationDispatchService` : fil in-app, heures calmes, plafond
// de push par 24 h, une seule ligne par élève et par jour.
//
// FERMÉ par défaut (`KPB_DAILY_CONTENT_ENABLED`). Coupé par l'élève avec la clé
// `daily_content`. Si la « bourse du jour » historique est elle aussi allumée
// (`KPB_DAILY_SCHOLARSHIP_ENABLED`), ce rendez-vous laisse le thème « bourse »
// à celle-ci : jamais deux pushs « bourse du jour » le même soir.
// ─────────────────────────────────────────────────

import { Injectable, Logger } from '@nestjs/common';
import { Cron } from '@nestjs/schedule';

import {
  localHourFor,
  utcOffsetHoursForCountry,
} from '../../common/country-timezone';
import { envFlag, envInt } from '../../common/env-read';
import { ParcoursService } from '../parcours/parcours.service';
import { PrismaService } from '../prisma/prisma.service';
import { DailyScholarshipService } from '../scholarships-index/daily-scholarship.service';
import { NotificationDispatchService } from './notification-dispatch.service';

const DAY_MS = 24 * 60 * 60 * 1000;
export const DAILY_CONTENT_KIND = 'daily_content';
export const DAILY_CONTENT_THEMES = ['scholarship', 'destination', 'story'] as const;
export type DailyContentTheme = (typeof DAILY_CONTENT_THEMES)[number];

export interface DailyContentPick {
  theme: DailyContentTheme;
  title: { fr: string; en: string };
  body: { fr: string; en: string };
  route: string;
  data: Record<string, string>;
  scholarshipId?: string;
}

function clip(text: string, max = 140): string {
  const flat = text.replace(/\s+/g, ' ').trim();
  return flat.length <= max ? flat : `${flat.slice(0, max - 1).trimEnd()}…`;
}

@Injectable()
export class DailyContentService {
  private readonly logger = new Logger(DailyContentService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly scholarships: DailyScholarshipService,
    private readonly parcours: ParcoursService,
    private readonly dispatch: NotificationDispatchService,
  ) {}

  private dayNumber(date: Date): number {
    return Math.floor(date.getTime() / DAY_MS);
  }

  /** Les thèmes du jour, dans l'ordre d'essai : celui du jour, puis les suivants. */
  themesFor(date: Date): DailyContentTheme[] {
    const all = DAILY_CONTENT_THEMES.filter(
      (t) => t !== 'scholarship' || !envFlag('KPB_DAILY_SCHOLARSHIP_ENABLED'),
    );
    const start = this.dayNumber(date) % all.length;
    return [...all.slice(start), ...all.slice(0, start)];
  }

  /** Le contenu du jour — le même pour tous. `null` si tous les thèmes sont vides. */
  async pickForDate(date: Date): Promise<DailyContentPick | null> {
    // Chaque thème revient tous les `n` jours : ce compteur avance d'un cran à
    // chacun de ses passages, pour ne pas reproposer le même contenu.
    const themes = this.themesFor(date);
    const turn = Math.floor(this.dayNumber(date) / themes.length);
    for (const theme of themes) {
      const pick =
        theme === 'scholarship'
          ? await this.scholarshipPick(date)
          : theme === 'destination'
            ? await this.destinationPick(turn)
            : await this.storyPick(turn);
      if (pick) return pick;
    }
    return null;
  }

  private async scholarshipPick(date: Date): Promise<DailyContentPick | null> {
    const s = await this.scholarships.pickForDate(date);
    if (!s) return null;
    return {
      theme: 'scholarship',
      title: { fr: '🎓 La bourse du jour', en: '🎓 Scholarship of the day' },
      body: {
        fr: clip(`${s.nameFr}${s.countryNameFr ? ` — ${s.countryNameFr}` : ''}. À découvrir avant la date limite.`),
        en: clip(`${s.nameEn || s.nameFr}${s.countryNameEn ? ` — ${s.countryNameEn}` : ''}. Worth a look before the deadline.`),
      },
      route: `/scholarships/${s.id}`,
      data: { theme: 'scholarship', scholarshipId: s.id },
      scholarshipId: s.id,
    };
  }

  private async destinationPick(turn: number): Promise<DailyContentPick | null> {
    const rows =
      (await this.prisma.execute((db) =>
        db.country.findMany({
          where: { isActive: true },
          orderBy: [{ displayOrder: 'asc' }, { id: 'asc' }],
          select: {
            id: true,
            flagEmoji: true,
            nameFr: true,
            nameEn: true,
            taglineFr: true,
            taglineEn: true,
          },
        }),
      )) ?? [];
    if (rows.length === 0) return null;
    const c = rows[turn % rows.length];
    return {
      theme: 'destination',
      title: {
        fr: clip(`${c.flagEmoji} Destination du jour : ${c.nameFr}`, 60),
        en: clip(`${c.flagEmoji} Destination of the day: ${c.nameEn || c.nameFr}`, 60),
      },
      body: {
        fr: clip(c.taglineFr || 'Études, coût de la vie, visa, bourses : tout ce qu’il faut savoir.'),
        en: clip(c.taglineEn || 'Studies, cost of living, visa, scholarships: all you need to know.'),
      },
      route: `/destinations/${c.id}`,
      data: { theme: 'destination', countryId: c.id },
    };
  }

  private async storyPick(turn: number): Promise<DailyContentPick | null> {
    const { items } = await this.parcours.listPublic();
    if (items.length === 0) return null;
    const s = items[turn % items.length];
    const line = (hook: string, title: string) => {
      const tail = hook.trim() || title.trim();
      const name = s.personName.trim();
      return clip(name && tail ? `${name} — ${tail}` : name || tail);
    };
    const isVideo = s.kind === 'video';
    return {
      theme: 'story',
      title: isVideo
        ? { fr: '🎬 La vidéo du jour', en: '🎬 Video of the day' }
        : { fr: '✨ Le parcours du jour', en: '✨ Story of the day' },
      body: {
        fr: line(s.hook.fr, s.title.fr),
        en: line(s.hook.en || s.hook.fr, s.title.en || s.title.fr),
      },
      route: `/parcours/${s.slug}`,
      data: { theme: 'story', storySlug: s.slug },
    };
  }

  @Cron('0 * * * *')
  async sendDaily(now = new Date()): Promise<{ inWindow: number; pushed: number }> {
    const none = { inWindow: 0, pushed: 0 };
    if (!envFlag('KPB_DAILY_CONTENT_ENABLED') || !this.prisma.isEnabled) return none;
    const sendHour = envInt('KPB_DAILY_CONTENT_HOUR', 18, 8, 20);

    const candidates =
      (await this.prisma.execute((db) =>
        db.userProfile.findMany({
          where: {
            accountType: 'student',
            NOT: { disabledNotificationTypes: { has: DAILY_CONTENT_KIND } },
          },
          select: { id: true, preferredLanguage: true, countryOfResidence: true },
        }),
      )) ?? [];
    const recipients = candidates.filter(
      (r) => localHourFor(now, utcOffsetHoursForCountry(r.countryOfResidence)) === sendHour,
    );
    if (recipients.length === 0) return none;

    // Le jour retenu est celui de l'élève : à 18 h locales, sa date du jour.
    // (Deux fuseaux éloignés peuvent donc voir deux thèmes différents à la
    // même heure UTC ; chacun n'en voit qu'un par jour.)
    let pushed = 0;
    const picks = new Map<string, DailyContentPick | null>();
    for (const r of recipients) {
      const offset = utcOffsetHoursForCountry(r.countryOfResidence);
      const local = new Date(now.getTime() + offset * 60 * 60 * 1000);
      const dateKey = local.toISOString().slice(0, 10);
      if (!picks.has(dateKey)) {
        picks.set(dateKey, await this.pickForDate(new Date(`${dateKey}T12:00:00.000Z`)));
      }
      const pick = picks.get(dateKey);
      if (!pick) continue;
      const outcome = await this.dispatch.dispatch({
        userId: r.id,
        kind: DAILY_CONTENT_KIND,
        dedupeKey: `daily-content:${dateKey}:${r.id}`,
        title: pick.title,
        body: pick.body,
        route: pick.route,
        data: pick.data,
        scholarshipId: pick.scholarshipId,
        preferredLanguage: r.preferredLanguage,
        countryOfResidence: r.countryOfResidence,
        now,
      });
      if (outcome === 'pushed') pushed += 1;
    }
    if ([...picks.values()].every((p) => p === null)) {
      this.logger.warn('Rendez-vous du jour : aucun contenu disponible, rien envoyé.');
    } else {
      this.logger.log(
        `Rendez-vous du jour : ${recipients.length} élève(s) à ${sendHour} h locales, ${pushed} push envoyé(s).`,
      );
    }
    return { inWindow: recipients.length, pushed };
  }
}
