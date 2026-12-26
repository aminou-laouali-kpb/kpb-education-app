import { randomUUID } from 'node:crypto';

import { AccountType, Prisma, PrismaClient } from '@prisma/client';

import type { PrismaService } from '../prisma/prisma.service';
import { MilestoneReminderService } from './milestone-reminder.service';
import type { NotificationDispatchService } from './notification-dispatch.service';

/**
 * Le JOUR où part chaque rappel d'échéance, contre un vrai PostgreSQL.
 *
 * La requête choisit une fenêtre de dates, puis le seuil exact trie. Tant que la
 * fenêtre s'arrêtait à minuit AU DÉBUT du dernier jour, le J-30 des bourses et
 * le J-7 des dossiers ne partaient jamais : ce jour-là la ligne n'était pas
 * lue, et le lendemain ce n'était plus un seuil. Une doublure de Prisma qui
 * rend les lignes sans regarder leur date ne peut pas le voir.
 *
 * Les jours sont comptés en UTC. Le serveur, lui, est à l'heure de Niamey, où
 * une clôture à 23:59:59 UTC tombe le lendemain : le script npm lance donc ces
 * tests avec `TZ=Africa/Niamey`. En UTC, un retour aux jours locaux passerait.
 *
 * Tout se passe dans une transaction annulée : rien à nettoyer.
 */
const describePostgres =
  process.env.KPB_RUN_POSTGRES_INTEGRATION === 'true'
    ? describe
    : describe.skip;

class Rollback extends Error {}

/**
 * 14 h à Budapest ; une date publiée sans heure (règle du catalogue) ; une date
 * saisie dans l'admin.
 */
const CLOSING_TIMES = ['13:00', '20:59:59', '23:59:59.999'];

describePostgres('Le jour de chaque rappel — intégration PostgreSQL', () => {
  jest.setTimeout(60_000);

  const prisma = new PrismaClient();
  const suffix = randomUUID().slice(0, 8);
  const userId = `remind-d-user-${suffix}`;

  afterAll(async () => {
    await prisma.$disconnect();
  });

  /** `days` jours après le 10/03/2031, à cette heure UTC. */
  function at(days: number, time: string): Date {
    const day = new Date(Date.UTC(2031, 2, 10 + days));
    return new Date(`${day.toISOString().slice(0, 10)}T${time}Z`);
  }
  /** Le passage du matin, `days` jours après le premier. */
  const pass = (days: number) => at(days, '08:00');

  /** Annule toujours ; un test raté garde son vrai message d'erreur. */
  async function rolledBack(
    body: (tx: Prisma.TransactionClient) => Promise<void>,
  ): Promise<void> {
    const run = prisma.$transaction(
      async (tx) => {
        await tx.userProfile.create({
          data: {
            id: userId,
            accountType: AccountType.student,
            preferredLanguage: 'fr',
            fullName: 'Rappel jours',
            email: `${userId}@example.test`,
            phone: '',
            countryOfResidence: 'Niger',
          },
        });
        await body(tx);
        throw new Rollback();
      },
      { maxWait: 5_000, timeout: 30_000 },
    );
    await run.catch((error: unknown) => {
      if (!(error instanceof Rollback)) throw error;
    });
  }

  /** Les clés des rappels de NOTRE élève à ce passage, triées. */
  async function keysAt(
    tx: Prisma.TransactionClient,
    now: Date,
  ): Promise<string[]> {
    const prismaService = {
      isEnabled: true,
      execute: async <T>(operation: (client: PrismaClient) => Promise<T>) =>
        operation(tx as unknown as PrismaClient),
    } as unknown as PrismaService;
    const service = new MilestoneReminderService(
      prismaService,
      {} as NotificationDispatchService,
    );
    return (await service.collectDueReminders(now))
      .filter((reminder) => reminder.user.id === userId)
      .map((reminder) => reminder.dedupeKey)
      .sort();
  }

  /**
   * Un passage par matin jusqu'au lendemain de l'échéance (dans `days` jours).
   * Rend « jours restants → clé » pour chaque rappel trouvé.
   */
  async function everyMorningUntil(
    tx: Prisma.TransactionClient,
    days: number,
  ): Promise<Array<[number, string]>> {
    const found: Array<[number, string]> = [];
    for (let day = 0; day <= days + 1; day += 1) {
      for (const key of await keysAt(tx, pass(day))) {
        found.push([days - day, key]);
      }
    }
    return found;
  }

  async function followScholarship(
    tx: Prisma.TransactionClient,
    key: string,
    deadlineAt: Date,
    dateConfidence?: 'confirmed' | 'estimated',
  ): Promise<string> {
    const id = `remind-d-${key}-${suffix}`;
    await tx.scholarship.create({
      data: {
        id,
        nameFr: `Bourse ${key}`,
        nameEn: `Scholarship ${key}`,
        countryId: 'gbr',
        levelEligibleFr: 'Master',
        levelEligibleEn: "Master's",
        typeOfFundingFr: 'Complète',
        typeOfFundingEn: 'Full',
        deadlineLabelFr: '—',
        deadlineLabelEn: '—',
        keyRequirementsFr: [],
        keyRequirementsEn: [],
        relatedFieldIds: [],
        isActive: true,
        moderationStatus: 'approved',
        deadlineAt,
        ...(dateConfidence
          ? {
              cycles: {
                create: {
                  academicYear: '2031-2032',
                  status: 'forecast' as const,
                  dateConfidence,
                },
              },
            }
          : {}),
      },
    });
    await tx.savedItem.create({
      data: { userId, itemType: 'scholarship', itemId: id },
    });
    return id;
  }

  async function openCase(
    tx: Prisma.TransactionClient,
    key: string,
    dates: { scheduledAt?: Date; taskDueAt?: Date },
  ): Promise<{ caseId: string; taskId: string }> {
    const caseId = `remind-d-case-${key}-${suffix}`;
    const taskId = `remind-d-task-${key}-${suffix}`;
    await tx.case.create({
      data: {
        id: caseId,
        referenceCode: `RD-${key}-${suffix}`,
        userId,
        type: 'consultation',
        status: 'in_progress',
        title: 'Dossier',
        description: '—',
        contextLabel: '—',
        nextStepTitle: 'Prochaine étape',
        nextStepDescription: '—',
        scheduledAt: dates.scheduledAt ?? null,
        ...(dates.taskDueAt
          ? {
              tasks: {
                create: {
                  id: taskId,
                  title: 'Relevé de notes',
                  status: 'pending',
                  dueAt: dates.taskDueAt,
                },
              },
            }
          : {}),
      },
    });
    return { caseId, taskId };
  }

  const appointmentKey = (caseId: string, days: number) =>
    `deadline:case-schedule:${caseId}:${userId}:d${days}`;
  const taskKey = (taskId: string, days: number) =>
    `deadline:case-task:${taskId}:${userId}:d${days}`;

  // ── Bourses suivies ─────────────────────────────────────────────────────

  it.each(CLOSING_TIMES)(
    'bourse close à %s UTC : chaque seuil une seule fois, le bon jour',
    async (time) => {
      await rolledBack(async (tx) => {
        const id = await followScholarship(tx, 'suivie', at(40, time));
        expect(await everyMorningUntil(tx, 40)).toEqual(
          [30, 14, 7, 3, 1, 0].map((days) => [
            days,
            `deadline:scholarship:${id}:2031-04-19:${userId}:d${days}`,
          ]),
        );
      });
    },
  );

  // York : 23 h 59 à Toronto. Le dernier rappel utile est celui de la veille.
  it('bourse close à 04:59 UTC, avant le passage : J-1 la veille, rien le jour même', async () => {
    await rolledBack(async (tx) => {
      const id = await followScholarship(tx, 'matin', at(40, '04:59'));
      expect(await everyMorningUntil(tx, 40)).toEqual(
        [30, 14, 7, 3, 1].map((days) => [
          days,
          `deadline:scholarship:${id}:2031-04-19:${userId}:d${days}`,
        ]),
      );
    });
  });

  it('J-30 : le 30e jour à toute heure, rien au 31e, jamais sur une date estimée', async () => {
    await rolledBack(async (tx) => {
      const due = [
        await followScholarship(tx, 'a-debut', at(30, '00:00')),
        await followScholarship(tx, 'b-midi', at(30, '13:00'), 'confirmed'),
        await followScholarship(tx, 'c-soir', at(30, '20:59:59')),
        await followScholarship(tx, 'd-fin', at(30, '23:59:59.999')),
      ];
      await followScholarship(tx, 'e-31e-jour', at(31, '00:00'));
      await followScholarship(tx, 'f-estimee', at(30, '13:00'), 'estimated');

      expect(await keysAt(tx, pass(0))).toEqual(
        due.map((id) => `deadline:scholarship:${id}:2031-04-09:${userId}:d30`),
      );
    });
  });

  // ── Dossiers ────────────────────────────────────────────────────────────

  it.each(CLOSING_TIMES)(
    'dossier, rendez-vous et tâche à %s UTC : chaque seuil une seule fois, le bon jour',
    async (time) => {
      await rolledBack(async (tx) => {
        const { caseId } = await openCase(tx, 'rdv', {
          scheduledAt: at(12, time),
        });
        const { taskId } = await openCase(tx, 'tache', {
          taskDueAt: at(12, time),
        });
        expect(await everyMorningUntil(tx, 12)).toEqual(
          [7, 3, 1, 0].flatMap((days) => [
            [days, appointmentKey(caseId, days)],
            [days, taskKey(taskId, days)],
          ]),
        );
      });
    },
  );

  it('J-7 : la tâche d’un dossier déjà lu pour son rendez-vous part aussi', async () => {
    await rolledBack(async (tx) => {
      const { caseId, taskId } = await openCase(tx, 'mixte', {
        scheduledAt: at(3, '13:00'),
        taskDueAt: at(7, '20:59:59'),
      });
      expect(await keysAt(tx, pass(0))).toEqual([
        appointmentKey(caseId, 3),
        taskKey(taskId, 7),
      ]);
    });
  });

  // ── Mise en ligne ───────────────────────────────────────────────────────

  // Une échéance par jour, aucun rappel déjà envoyé : c'est le premier passage
  // après un déploiement. Les seuils manqués ne se rattrapent pas.
  it('premier passage : seuls les seuils du jour partent, sans rattrapage', async () => {
    await rolledBack(async (tx) => {
      const expected: string[] = [];
      for (let day = 0; day <= 35; day += 1) {
        const closing = at(day, '23:59:59.999');
        const id = await followScholarship(tx, `j${day}`, closing);
        if ([0, 1, 3, 7, 14, 30].includes(day)) {
          const ymd = closing.toISOString().slice(0, 10);
          expected.push(`deadline:scholarship:${id}:${ymd}:${userId}:d${day}`);
        }
      }
      for (let day = 0; day <= 10; day += 1) {
        const { caseId, taskId } = await openCase(tx, `j${day}`, {
          scheduledAt: at(day, '20:59:59'),
          taskDueAt: at(day, '20:59:59'),
        });
        if ([0, 1, 3, 7].includes(day)) {
          expected.push(appointmentKey(caseId, day), taskKey(taskId, day));
        }
      }
      expect(await keysAt(tx, pass(0))).toEqual(expected.sort());
    });
  });
});
