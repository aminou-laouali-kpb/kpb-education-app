import { randomUUID } from 'node:crypto';

import { BadRequestException, NotFoundException } from '@nestjs/common';
import { ModuleRef } from '@nestjs/core';
import {
  AccountType,
  CaseStatus,
  CaseType,
  InternalRole as DbInternalRole,
  PrismaClient,
} from '@prisma/client';

import { InternalRole } from '../../common/enums/internal-role.enum';
import { CampaignMailService } from '../notifications/campaign-mail.service';
import { PushSenderService } from '../notifications/push-sender.service';
import { PrismaService } from '../prisma/prisma.service';
import { CaseAlertCronService } from './case-alert-cron.service';
import { CaseLeadMailService } from './case-lead-mail.service';
import { CasesService } from './cases.service';

/**
 * Suivi des demandes sur un vrai Postgres : files « à traiter », actions de
 * l'équipe, coordonnées réservées au dossier ouvert, reprise des alertes et
 * rappel quotidien. Même base jetable que `cases-admin-list.postgres.spec.ts`.
 */
const describePostgres =
  process.env.KPB_RUN_POSTGRES_INTEGRATION === 'true'
    ? describe
    : describe.skip;

const HOUR = 60 * 60 * 1000;
const DAY = 24 * HOUR;

describePostgres('suivi des demandes — intégration PostgreSQL', () => {
  const prisma = new PrismaClient();
  const s = randomUUID();
  const mark = `SUI-${s.slice(0, 8).toUpperCase()}`;
  const userId = `sui-awa-${s}`;
  const staffId = `sui-staff-${s}`;
  const counsellorId = `sui-counsellor-${s}`;
  const now = Date.now();
  const id = (name: string) => `sui-${name}-${s}`;
  const db = {
    isEnabled: true,
    execute: (fn: (p: PrismaClient) => Promise<unknown>) => fn(prisma),
    tryExecute: (fn: (p: PrismaClient) => Promise<unknown>) => fn(prisma),
  } as unknown as PrismaService;
  const broadcast: Array<Record<string, unknown>> = [];
  const service = new CasesService(
    db,
    {
      get: () => ({
        emitCaseUpdated: (_: string, payload: Record<string, unknown>) =>
          broadcast.push(payload),
        emitCaseMessage: () => undefined,
      }),
    } as unknown as ModuleRef,
    { sendToUser: async () => true } as unknown as PushSenderService,
  );
  const admin = { id: 'sui-admin', role: InternalRole.Admin, fullName: 'Admin KPB' };
  const fatou = {
    id: staffId,
    role: InternalRole.Counselor,
    fullName: `Fatou ${mark}`,
  };

  const seedCase = (
    name: string,
    ageMs: number,
    data: Record<string, unknown> = {},
  ) =>
    prisma.case.create({
      data: {
        id: id(name),
        referenceCode: `${mark}-${name}`,
        userId,
        type: CaseType.consultation,
        status: CaseStatus.counselor_assigned,
        title: `Demande ${name}`,
        description: 'd',
        contextLabel: 'c',
        nextStepTitle: 'Un conseiller t’a été attribué',
        nextStepDescription: 'te contactera bientôt',
        assignedAdvisorName: `Fatou ${mark}`,
        counsellorId,
        leadTag: 'to_follow_up',
        lastCommercialInteractionAt: new Date(now - ageMs),
        teamAlertedAt: new Date(now - ageMs),
        createdAt: new Date(now - ageMs),
        ...data,
      },
    });

  const names = async (followUp: any, staff: any = admin) =>
    (await service.findAllForAdmin(staff, { q: mark, followUp })).items
      .map((item) => item.referenceCode.slice(mark.length + 1))
      .sort();

  beforeAll(async () => {
    await prisma.userProfile.create({
      data: {
        id: userId,
        accountType: AccountType.student,
        fullName: 'Awa Diallo',
        email: `${userId}@example.test`,
        phone: '+22790000099',
        whatsApp: '+22790000098',
        // L'app enregistre le nom français du pays, pas son code.
        countryOfResidence: 'Niger',
        preferredLanguage: 'fr',
      },
    });
    await prisma.adminUser.create({
      data: {
        id: staffId,
        fullName: fatou.fullName,
        email: `${staffId}@example.test`,
        role: DbInternalRole.counselor,
        languageScope: ['fr'],
      },
    });
    await prisma.counsellor.create({
      data: {
        id: counsellorId,
        fullName: fatou.fullName,
        email: `${counsellorId}@example.test`,
        phone: '+22790000001',
        countryOfResidence: 'NE',
        bioFr: '',
        bioEn: '',
        adminUserId: staffId,
        isActive: true,
      },
    });
    await seedCase('neuf', 2 * HOUR);
    await seedCase('retard', 30 * HOUR);
    await seedCase('vieux', 60 * DAY);
    await seedCase('autre', 40 * HOUR, {
      assignedAdvisorName: 'Quelqu’un d’autre',
      counsellorId: null,
    });
    await seedCase('avance', 40 * HOUR, { status: CaseStatus.documents_needed });
    await seedCase('clos', 40 * HOUR, { status: CaseStatus.cancelled });
    // Un signalement interne n'est pas une demande d'élève.
    await seedCase('signalement', 40 * HOUR, {
      description: 'TRUST_AND_SAFETY_REPORT contenu signalé',
    });
  });

  afterAll(async () => {
    const where = { case: { userId } };
    await prisma.caseTimelineEvent.deleteMany({ where });
    await prisma.caseDocument.deleteMany({ where });
    await prisma.caseInternalNote.deleteMany({ where });
    await prisma.caseMessage.deleteMany({ where });
    await prisma.userNotification.deleteMany({ where: { userId } });
    await prisma.case.deleteMany({ where: { userId } });
    await prisma.counsellor.deleteMany({ where: { id: counsellorId } });
    await prisma.adminUser.deleteMany({ where: { id: staffId } });
    await prisma.userProfile.deleteMany({ where: { id: userId } });
    await prisma.$disconnect();
  });

  it('range chaque demande dans sa file, sans mêler les anciennes', async () => {
    expect(await names('todo')).toEqual(['autre', 'neuf', 'retard']);
    expect(await names('overdue')).toEqual(['autre', 'retard']);
    expect(await names('backlog')).toEqual(['vieux']);
    // Un conseiller ne voit que les siennes, quelle que soit la file.
    expect(await names('todo', fatou)).toEqual(['neuf', 'retard']);
    const summary = await service.adminCaseListSummary(fatou);
    expect(summary.followUp).toEqual({ todo: 2, overdue: 1, backlog: 1 });
  });

  it('les coordonnées sont dans le dossier ouvert, jamais dans la liste', async () => {
    const detail = await service.findOneForAdmin(id('neuf'), fatou);
    expect(detail.studentContact).toMatchObject({
      phone: '+22790000099',
      whatsApp: '+22790000098',
      countryOfResidence: 'NE',
    });
    const page = await service.findAllForAdmin(admin, { q: mark });
    expect(JSON.stringify(page)).not.toContain('+2279000');
  });

  it('« Contacté » fait avancer le dossier, le dit à l’élève et laisse une trace', async () => {
    const result = await service.recordFollowUp(
      id('neuf'),
      { outcome: 'contacted', channel: 'whatsapp', note: 'Veut la France.' },
      fatou,
    );

    expect(result.status).toBe('in_progress');
    expect(result.leadTag).toBe('to_follow_up');
    expect(result.firstContactAt).not.toBeNull();
    expect(result.lastContactByName).toBe(fatou.fullName);
    expect(result.nextStepDescription).toContain('sur WhatsApp');
    expect(result.internalNotes[0].body).toBe(
      'Suivi : Contacté (WhatsApp). Veut la France.',
    );
    expect(result.timeline.map((e: { title: string }) => e.title)).toEqual(['Premier contact']);
    expect(await names('todo')).toEqual(['autre', 'retard']);
    expect(await names('contacted')).toEqual(['neuf']);
    // Ce qui part vers l'élève ne contient ni note, ni coordonnées, ni étiquette.
    const sent = JSON.stringify(broadcast.at(-1));
    expect(sent).not.toContain('Veut la France');
    expect(sent).not.toContain('+2279000');
    expect(broadcast.at(-1)).toMatchObject({ leadTag: null, lastContactAt: null });
  });

  it('un second « Contacté » garde la date du premier et n’ajoute rien chez l’élève', async () => {
    const before = await service.findOneForAdmin(id('neuf'), admin);
    const after = await service.recordFollowUp(
      id('neuf'),
      { outcome: 'contacted', channel: 'phone' },
      admin,
    );
    expect(after.firstContactAt).toBe(before.firstContactAt);
    expect(after.timeline).toHaveLength(1);
    expect(after.nextStepDescription).toBe(before.nextStepDescription);
    expect(after.internalNotes).toHaveLength(2);
  });

  it('qualifié, puis « Contacté » : la qualification reste', async () => {
    await service.recordFollowUp(id('neuf'), { outcome: 'qualified' }, admin);
    const result = await service.recordFollowUp(
      id('neuf'),
      { outcome: 'contacted' },
      admin,
    );
    expect(result.leadTag).toBe('qualified');
    expect(await names('qualified')).toEqual(['neuf']);
  });

  it('« Perdu » met en pause sans fermer ; « Contacté » le reprend', async () => {
    const lost = await service.recordFollowUp(id('retard'), { outcome: 'lost' }, admin);
    expect(lost.status).toBe('counselor_assigned');
    expect(lost.nextStepTitle).toBe('Ton dossier est en pause');
    expect(await names('todo')).toEqual(['autre']);

    const back = await service.recordFollowUp(
      id('retard'),
      { outcome: 'contacted' },
      admin,
    );
    expect(back.leadTag).toBe('to_follow_up');
    expect(back.status).toBe('in_progress');
    expect(back.nextStepTitle).not.toContain('pause');
  });

  it('« Remettre à traiter » annule un clic, mais pas un dossier déjà avancé', async () => {
    const back = await service.recordFollowUp(
      id('retard'),
      { outcome: 'reopened' },
      admin,
    );
    expect(back.status).toBe('counselor_assigned');
    expect(back.firstContactAt).toBeNull();
    expect(await names('todo')).toEqual(['autre', 'retard']);
    // Sinon la réattribution automatique croirait le dossier déjà traité.
    const row = await prisma.case.findUniqueOrThrow({ where: { id: id('retard') } });
    expect(row.lastCommercialInteractionAt).toBeNull();
    await expect(
      service.recordFollowUp(id('avance'), { outcome: 'reopened' }, admin),
    ).rejects.toThrow(BadRequestException);
  });

  it('un statut choisi par un conseiller n’est jamais remplacé', async () => {
    const result = await service.recordFollowUp(
      id('avance'),
      { outcome: 'contacted', channel: 'email' },
      admin,
    );
    expect(result.status).toBe('documents_needed');
    expect(result.nextStepDescription).toBe('te contactera bientôt');
  });

  it('une pièce envoyée par l’élève ne le sort pas de la file', async () => {
    await service.uploadDocument(id('autre'), { title: 'Relevé' }, userId);
    expect(await names('todo')).toContain('autre');
    const [event] = await prisma.caseTimelineEvent.findMany({
      where: { caseId: id('autre'), title: 'Document ajouté' },
    });
    expect(event.status).toBe('counselor_assigned');

    await service.uploadDocument(id('avance'), { title: 'Relevé' }, userId);
    const moved = await prisma.case.findUniqueOrThrow({ where: { id: id('avance') } });
    expect(moved.status).toBe('under_review');
  });

  it('un conseiller n’agit pas sur le dossier d’un autre', async () => {
    await expect(
      service.recordFollowUp(id('autre'), { outcome: 'contacted' }, fatou),
    ).rejects.toThrow(NotFoundException);
    expect(await names('todo')).toContain('autre');
  });

  it('une réponse dans le fil vaut contact ; un message de l’élève, non', async () => {
    await service.createMessage(id('autre'), { body: 'Bonjour' }, userId);
    expect(await names('todo')).toContain('autre');
    await service.createMessage(
      id('autre'),
      { body: 'Bonjour Awa' },
      { userId: admin.id, role: InternalRole.Admin, fullName: admin.fullName },
    );
    expect(await names('todo')).not.toContain('autre');
  });

  describe('alertes', () => {
    const outbox: Array<{ to: string; subject: string; text: string }> = [];
    let providerUp = false;
    const mail = {
      isEnabled: true,
      send: async (to: string, subject: string, text: string) => {
        if (!providerUp) return false;
        outbox.push({ to, subject, text });
        return true;
      },
    } as unknown as CampaignMailService;
    const cron = new CaseAlertCronService(db, new CaseLeadMailService(db, mail));
    const previous = process.env.KPB_LEAD_ALERT_EMAILS;

    beforeAll(async () => {
      process.env.KPB_LEAD_ALERT_EMAILS = 'equipe@example.test';
      await seedCase('muet', 20 * 60 * 1000, { teamAlertedAt: null });
      await seedCase('tout-neuf', 60 * 1000, { teamAlertedAt: null });
      // Fournisseur en panne depuis 23 h : un essai toutes les 10 minutes.
      await seedCase('longue-panne', 23 * HOUR, {
        teamAlertedAt: null,
        teamAlertAttempts: 138,
      });
    });
    afterAll(() => {
      if (previous === undefined) delete process.env.KPB_LEAD_ALERT_EMAILS;
      else process.env.KPB_LEAD_ALERT_EMAILS = previous;
    });
    const state = () =>
      prisma.case.findUniqueOrThrow({
        where: { id: id('muet') },
        select: { teamAlertedAt: true, teamAlertAttempts: true },
      });

    it('renvoie l’alerte jusqu’à ce qu’elle parte, puis s’arrête', async () => {
      await cron.retryUnsentAlerts();
      expect(await state()).toEqual({ teamAlertedAt: null, teamAlertAttempts: 1 });

      providerUp = true;
      await cron.retryUnsentAlerts();
      expect((await state()).teamAlertedAt).not.toBeNull();
      const sheets = () =>
        outbox.filter((m) => m.subject.includes(`${mark}-muet`) && m.to === 'equipe@example.test');
      expect(sheets()).toHaveLength(1);
      expect(outbox.some((m) => m.subject.includes('longue-panne'))).toBe(true);
      // Créé il y a une minute : l'envoi normal est peut-être encore en cours.
      expect(outbox.some((m) => m.subject.includes('tout-neuf'))).toBe(false);

      await cron.retryUnsentAlerts();
      expect(sheets()).toHaveLength(1);
    });

    it('le conseiller attribué est prévenu, sans les coordonnées de l’élève', () => {
      const notice = outbox.find(
        (m) =>
          m.to === `${counsellorId}@example.test` &&
          m.subject.includes(`${mark}-muet`),
      );
      expect(notice).toBeDefined();
      expect(notice?.text).not.toContain('+2279000');
      expect(notice?.text).not.toContain('Awa');
    });

    it('le rappel quotidien liste les retards, sans coordonnées', async () => {
      outbox.length = 0;
      expect(await cron.remindOverdueCases()).toBe(1);
      expect(outbox[0].text).toContain(`${mark}-retard`);
      expect(outbox[0].text).not.toContain(`${mark}-muet`);
      expect(outbox[0].text).not.toContain(`${mark}-vieux`);
      expect(outbox[0].text).not.toContain('+2279000');
      expect(outbox[0].text).toContain('/cases?followUp=overdue');
    });
  });
});
