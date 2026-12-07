// ─────────────────────────────────────────────────
// « Nouvelle bourse dans l'app » — annonce automatique à tous les comptes.
//
// Toutes les heures, on regarde les bourses PUBLIQUES (même règle que la vue
// publique : active, approuvée, vérifiée, non expirée) créées depuis moins de
// `KPB_NEW_SCHOLARSHIP_MAX_AGE_DAYS` jours (14 par défaut). Chaque compte dont
// l'heure LOCALE est `KPB_NEW_SCHOLARSHIP_HOUR` (12 h par défaut) reçoit UNE
// notification pour celles qu'on ne lui a pas encore annoncées : une bourse →
// son nom ; plusieurs → « N nouvelles bourses ». Chaque bourse annoncée laisse
// une ligne dans le fil de l'app.
//
// Pas d'état à part, pas de migration : la mémoire de « déjà annoncée à ce
// compte » est la ligne `UserNotification` elle-même (clé
// `new-scholarship:<bourse>:<compte>`). Rejouer le cron ne renvoie donc rien.
//
// Passe par `NotificationDispatchService` : heures calmes, plafond de push par
// 24 h, fil in-app. FERMÉ par défaut (`KPB_NEW_SCHOLARSHIP_PUSH_ENABLED`).
//
// Limite connue : une fiche restée « en attente » plus de 14 jours avant d'être
// approuvée n'est pas annoncée ici (son `createdAt` est trop ancien) — elle
// reste annonçable par une campagne de l'admin.
// ─────────────────────────────────────────────────

import { Injectable, Logger } from '@nestjs/common';
import { Cron } from '@nestjs/schedule';
import { Prisma } from '@prisma/client';

import {
  localHourFor,
  utcOffsetHoursForCountry,
} from '../../common/country-timezone';
import { envFlag, envInt } from '../../common/env-read';
import { publicScholarshipWhere } from '../../common/public-scholarship-where';
import { NotificationDispatchService } from '../notifications/notification-dispatch.service';
import { PrismaService } from '../prisma/prisma.service';

const DAY_MS = 24 * 60 * 60 * 1000;
export const NEW_SCHOLARSHIP_KIND = 'new_scholarship';
export const NEW_SCHOLARSHIP_OPT_OUT = 'new_scholarship';
/** Lignes de fil écrites par compte et par passage (import massif : le reste suit le lendemain). */
const MAX_ROWS_PER_USER = 30;
const USER_BATCH = 500;

interface NewScholarship {
  id: string;
  nameFr: string;
  nameEn: string;
  countryNameFr: string | null;
  countryNameEn: string | null;
}

export function newScholarshipKey(scholarshipId: string, userId: string) {
  return `new-scholarship:${scholarshipId}:${userId}`;
}

function label(s: NewScholarship, lang: 'fr' | 'en'): string {
  const name = lang === 'en' ? s.nameEn || s.nameFr : s.nameFr;
  const country = lang === 'en' ? s.countryNameEn : s.countryNameFr;
  return country ? `${name} — ${country}` : name;
}

@Injectable()
export class NewScholarshipAnnouncerService {
  private readonly logger = new Logger(NewScholarshipAnnouncerService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly dispatch: NotificationDispatchService,
  ) {}

  /** Bourses publiques récentes, la plus récente d'abord. */
  async recentPublic(now: Date): Promise<NewScholarship[]> {
    const maxAgeDays = envInt('KPB_NEW_SCHOLARSHIP_MAX_AGE_DAYS', 14, 1, 60);
    return (
      (await this.prisma.execute((db) =>
        db.scholarship.findMany({
          where: {
            ...publicScholarshipWhere(now),
            createdAt: { gte: new Date(now.getTime() - maxAgeDays * DAY_MS) },
          },
          orderBy: [{ createdAt: 'desc' }, { id: 'asc' }],
          select: {
            id: true,
            nameFr: true,
            nameEn: true,
            countryNameFr: true,
            countryNameEn: true,
          },
        }),
      )) ?? []
    );
  }

  @Cron('0 * * * *')
  async announce(now = new Date()): Promise<{ pushed: number; users: number }> {
    const none = { pushed: 0, users: 0 };
    if (!envFlag('KPB_NEW_SCHOLARSHIP_PUSH_ENABLED') || !this.prisma.isEnabled) {
      return none;
    }
    const fresh = await this.recentPublic(now);
    if (fresh.length === 0) return none;
    const sendHour = envInt('KPB_NEW_SCHOLARSHIP_HOUR', 12, 8, 20);
    const freshIds = fresh.map((s) => s.id);

    const everyone =
      (await this.prisma.execute((db) =>
        db.userProfile.findMany({
          where: {
            NOT: { disabledNotificationTypes: { has: NEW_SCHOLARSHIP_OPT_OUT } },
          },
          select: {
            id: true,
            preferredLanguage: true,
            countryOfResidence: true,
          },
        }),
      )) ?? [];
    const due = everyone.filter(
      (u) =>
        localHourFor(now, utcOffsetHoursForCountry(u.countryOfResidence)) ===
        sendHour,
    );

    let pushed = 0;
    let users = 0;
    for (let i = 0; i < due.length; i += USER_BATCH) {
      const batch = due.slice(i, i + USER_BATCH);
      const known =
        (await this.prisma.execute((db) =>
          db.userNotification.findMany({
            where: {
              kind: NEW_SCHOLARSHIP_KIND,
              userId: { in: batch.map((u) => u.id) },
              scholarshipId: { in: freshIds },
            },
            select: { userId: true, scholarshipId: true },
          }),
        )) ?? [];
      const seen = new Set(known.map((k) => `${k.userId}|${k.scholarshipId}`));

      for (const u of batch) {
        const todo = fresh.filter((s) => !seen.has(`${u.id}|${s.id}`));
        if (todo.length === 0) continue;
        users += 1;
        const [lead, ...others] = todo;
        const n = todo.length;
        const names = (lang: 'fr' | 'en') =>
          todo
            .slice(0, 2)
            .map((s) => (lang === 'en' ? s.nameEn || s.nameFr : s.nameFr))
            .join(', ');
        const outcome = await this.dispatch.dispatch({
          userId: u.id,
          kind: NEW_SCHOLARSHIP_KIND,
          dedupeKey: newScholarshipKey(lead.id, u.id),
          title:
            n === 1
              ? { fr: '🎓 Nouvelle bourse dans l’app', en: '🎓 New scholarship in the app' }
              : {
                  fr: `🎓 ${n} nouvelles bourses dans l’app`,
                  en: `🎓 ${n} new scholarships in the app`,
                },
          body:
            n === 1
              ? {
                  fr: `${label(lead, 'fr')}. Regarde si elle est pour toi.`,
                  en: `${label(lead, 'en')}. See if it fits you.`,
                }
              : {
                  fr: `${names('fr')}${n > 2 ? '…' : ''} Regarde si l’une est pour toi.`,
                  en: `${names('en')}${n > 2 ? '…' : ''} See if one fits you.`,
                },
          route: n === 1 ? `/scholarships/${lead.id}` : '/scholarships',
          data: { scholarshipId: lead.id, count: String(n) },
          scholarshipId: lead.id,
          preferredLanguage: u.preferredLanguage,
          countryOfResidence: u.countryOfResidence,
          now,
        });
        if (outcome === 'pushed') pushed += 1;
        // `skipped` = rien d'écrit (panne) : on ne marque pas les autres, le
        // compte sera repris au prochain passage à cette heure.
        if (outcome === 'skipped' || others.length === 0) continue;

        // Les autres bourses du lot : une ligne de fil chacune, sans push — le
        // push groupé vient de les annoncer. Elles sont ainsi « déjà annoncées ».
        await this.prisma.execute((db) =>
          db.userNotification.createMany({
            data: others.slice(0, MAX_ROWS_PER_USER).map((s) => ({
              userId: u.id,
              scholarshipId: s.id,
              kind: NEW_SCHOLARSHIP_KIND,
              dedupeKey: newScholarshipKey(s.id, u.id),
              titleFr: 'Nouvelle bourse dans l’app',
              titleEn: 'New scholarship in the app',
              bodyFr: label(s, 'fr'),
              bodyEn: label(s, 'en'),
              route: `/scholarships/${s.id}`,
              data: { scholarshipId: s.id } as Prisma.InputJsonValue,
              createdAt: now,
            })),
            skipDuplicates: true,
          }),
        );
      }
    }

    if (users > 0) {
      this.logger.log(
        `Nouvelles bourses (${fresh.length}) : ${users} compte(s) à ${sendHour} h locales, ${pushed} push envoyé(s).`,
      );
    }
    return { pushed, users };
  }
}
