import { Injectable, Logger } from "@nestjs/common";
import { Cron } from "@nestjs/schedule";

import { PrismaService } from "../prisma/prisma.service";
import { followUpQueueWhere } from "./case-follow-up";
import { CaseLeadMailService } from "./case-lead-mail.service";

// Aucune demande ne doit rester inconnue de l'équipe.
//
// 1. Reprise des alertes « nouveau dossier ». L'e-mail partait une seule fois,
//    à la création ; un échec (fournisseur, réseau du serveur) n'était que
//    journalisé, et personne n'apprenait que le dossier existait.
// 2. Rappel quotidien des demandes sans premier contact depuis plus de 24 h.

const MINUTE_MS = 60 * 1000;
const HOUR_MS = 60 * MINUTE_MS;

/** L'envoi lancé à la création a d'abord le temps d'aboutir. */
export const ALERT_RETRY_AFTER_MS = 5 * MINUTE_MS;
/** Au-delà d'un jour, le rappel quotidien prend le relais. */
export const ALERT_RETRY_WINDOW_MS = 24 * HOUR_MS;
/**
 * Un essai toutes les 10 min pendant un jour (144), plus l'envoi initial : la
 * vraie limite est la fenêtre ci-dessus. Plus bas, une panne de deux heures
 * suffisait à abandonner l'alerte.
 */
export const ALERT_MAX_ATTEMPTS = 150;
const ALERT_BATCH = 20;

export const REMINDER_ITEMS = 20;
const THREE_DAYS_MS = 72 * HOUR_MS;

@Injectable()
export class CaseAlertCronService {
  private readonly logger = new Logger(CaseAlertCronService.name);
  private retrying = false;

  constructor(
    private readonly prismaService: PrismaService,
    private readonly leadMail: CaseLeadMailService,
  ) {}

  @Cron("3-59/10 * * * *")
  async retryUnsentAlerts(now: Date = new Date()): Promise<number> {
    if (!this.prismaService.isEnabled || this.retrying) return 0;
    this.retrying = true;
    try {
      const pending = await this.prismaService.tryExecute((prisma) =>
        prisma.case.findMany({
          where: {
            teamAlertedAt: null,
            teamAlertAttempts: { lt: ALERT_MAX_ATTEMPTS },
            createdAt: {
              gte: new Date(now.getTime() - ALERT_RETRY_WINDOW_MS),
              lt: new Date(now.getTime() - ALERT_RETRY_AFTER_MS),
            },
          },
          include: { user: true },
          orderBy: { createdAt: "asc" },
          take: ALERT_BATCH,
        }),
      );
      let sent = 0;
      for (const record of pending ?? []) {
        if ((await this.leadMail.notifyNewCase(record)) === "sent") sent += 1;
      }
      if (sent > 0) {
        this.logger.log(`Resent ${sent} new-case alert(s).`);
      }
      return sent;
    } catch {
      this.logger.warn("New-case alert retry failed.");
      return 0;
    } finally {
      this.retrying = false;
    }
  }

  /** 7 h 12 UTC : 8 h 12 à Niamey et Cotonou, avant la journée de travail. */
  @Cron("12 7 * * *", { timeZone: "UTC" })
  async remindOverdueCases(now: Date = new Date()): Promise<number> {
    if (!this.prismaService.isEnabled) return 0;
    try {
      const where = followUpQueueWhere("overdue", now);
      const [total, overThreeDays, items] = await Promise.all([
        this.prismaService.tryExecute((prisma) => prisma.case.count({ where })),
        this.prismaService.tryExecute((prisma) =>
          prisma.case.count({
            where: {
              AND: [
                where,
                { createdAt: { lt: new Date(now.getTime() - THREE_DAYS_MS) } },
              ],
            },
          }),
        ),
        this.prismaService.tryExecute((prisma) =>
          prisma.case.findMany({
            where,
            orderBy: { createdAt: "desc" },
            take: REMINDER_ITEMS,
            select: {
              referenceCode: true,
              type: true,
              assignedAdvisorName: true,
              createdAt: true,
              user: { select: { fullName: true } },
            },
          }),
        ),
      ]);
      if (!total) return 0;
      return await this.leadMail.sendDailyReminder({
        now,
        total,
        overThreeDays: overThreeDays ?? 0,
        items: (items ?? []).map((item) => ({
          referenceCode: item.referenceCode,
          type: item.type,
          assignedAdvisorName: item.assignedAdvisorName,
          createdAt: item.createdAt,
          studentName: item.user?.fullName,
        })),
      });
    } catch {
      this.logger.warn("Daily case reminder failed.");
      return 0;
    }
  }
}
