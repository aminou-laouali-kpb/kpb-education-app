// Suivi des demandes : règles pures, partagées par la liste de
// l'administration, l'action « Contacté / Qualifié / Converti / Perdu » et le
// rappel quotidien.
//
// ## Pourquoi (audit du 22/12/2026)
//
// Un dossier naît « conseiller attribué » + « à relancer », et rien ne le
// faisait avancer : 1 542 dossiers sur 1 544 étaient encore dans cet état. Les
// conseillers répondent sur WhatsApp, hors de l'administration, qui ne montrait
// ni le téléphone de l'élève ni de quoi noter ce contact.

import type { Prisma } from "@prisma/client";

import { CaseStatus } from "../../common/enums/case-status.enum";

export const FOLLOW_UP_OUTCOMES = [
  "contacted",
  "qualified",
  "converted",
  "lost",
  /** Annule un clic par erreur : le dossier revient dans « à traiter ». */
  "reopened",
] as const;
export type FollowUpOutcome = (typeof FOLLOW_UP_OUTCOMES)[number];

export const CONTACT_CHANNELS = ["whatsapp", "phone", "email"] as const;
export type ContactChannel = (typeof CONTACT_CHANNELS)[number];

/** Files de la liste de l'administration (`GET /admin/cases?followUp=`). */
export const FOLLOW_UP_QUEUES = [
  "todo",
  "overdue",
  "backlog",
  "contacted",
  "qualified",
  "converted",
  "lost",
] as const;
export type FollowUpQueue = (typeof FOLLOW_UP_QUEUES)[number];

/** Au-delà, un dossier jamais contacté est en retard. */
export const FOLLOW_UP_OVERDUE_MS = 24 * 60 * 60 * 1000;

/**
 * « À traiter » s'arrête à 30 jours. Les dossiers plus anciens datent d'avant
 * ce suivi : personne ne sait lesquels ont été contactés sur WhatsApp. Les
 * mélanger aux demandes du jour rendrait la file inutilisable ; ils gardent
 * leur propre file (`backlog`).
 */
export const FOLLOW_UP_WINDOW_MS = 30 * 24 * 60 * 60 * 1000;

/** Les statuts posés par la création : personne n'a encore agi. */
export const UNTOUCHED_STATUSES: CaseStatus[] = [
  CaseStatus.Submitted,
  CaseStatus.CounselorAssigned,
];

const CLOSED_STATUSES: CaseStatus[] = [
  CaseStatus.Completed,
  CaseStatus.Rejected,
  CaseStatus.Cancelled,
];

const UNCLASSIFIED: Prisma.CaseWhereInput = {
  OR: [{ leadTag: null }, { leadTag: "to_follow_up" }],
};

/**
 * Les signalements « sécurité » passent par la création de dossier sans être
 * des demandes d'élèves : personne n'a à les « contacter ».
 */
export const INTERNAL_REPORT_PREFIXES = {
  description: "TRUST_AND_SAFETY_REPORT",
  title: "AI content report",
  contextLabel: "Trust & Safety",
} as const;

const NEVER_CONTACTED: Prisma.CaseWhereInput = {
  firstContactAt: null,
  status: { in: UNTOUCHED_STATUSES },
  ...UNCLASSIFIED,
  NOT: {
    OR: [
      { description: { startsWith: INTERNAL_REPORT_PREFIXES.description } },
      { title: { startsWith: INTERNAL_REPORT_PREFIXES.title } },
      { contextLabel: { startsWith: INTERNAL_REPORT_PREFIXES.contextLabel } },
    ],
  },
};

export function followUpQueueWhere(
  queue: FollowUpQueue,
  now: Date,
): Prisma.CaseWhereInput {
  const windowStart = new Date(now.getTime() - FOLLOW_UP_WINDOW_MS);
  switch (queue) {
    case "todo":
      return { ...NEVER_CONTACTED, createdAt: { gte: windowStart } };
    case "overdue":
      return {
        ...NEVER_CONTACTED,
        createdAt: {
          gte: windowStart,
          lt: new Date(now.getTime() - FOLLOW_UP_OVERDUE_MS),
        },
      };
    case "backlog":
      return { ...NEVER_CONTACTED, createdAt: { lt: windowStart } };
    case "contacted":
      return {
        firstContactAt: { not: null },
        status: { notIn: CLOSED_STATUSES },
        ...UNCLASSIFIED,
      };
    default:
      return { leadTag: queue };
  }
}

/** Ce que l'élève lit dans son dossier (français : seule langue livrée). */
export function contactStepFor(
  advisorName: string | null | undefined,
  channel?: ContactChannel | null,
): { title: string; description: string } {
  const who = advisorName?.trim() || "L’équipe KPB";
  const description = {
    whatsapp: `${who} t’a écrit sur WhatsApp. Réponds à son message pour avancer.`,
    phone: `${who} a cherché à te joindre par téléphone. Si tu as manqué l’appel, écris à l’équipe KPB sur WhatsApp.`,
    email: `${who} t’a écrit par e-mail. Regarde aussi dans tes spams.`,
  };
  return {
    title: "Ton conseiller est en contact avec toi",
    description: channel
      ? description[channel]
      : `${who} suit ta demande et échange avec toi.`,
  };
}

export const PAUSED_STEP = {
  title: "Ton dossier est en pause",
  description: "Écris à l’équipe KPB sur WhatsApp quand tu veux le reprendre.",
};

const OUTCOME_LABELS: Record<FollowUpOutcome, string> = {
  contacted: "Contacté",
  qualified: "Qualifié",
  converted: "Converti",
  lost: "Perdu",
  reopened: "Remis à traiter",
};

const CHANNEL_LABELS: Record<ContactChannel, string> = {
  whatsapp: "WhatsApp",
  phone: "téléphone",
  email: "e-mail",
};

/** La trace interne d'une action : jamais montrée à l'élève. */
export function followUpNoteBody(
  outcome: FollowUpOutcome,
  channel?: ContactChannel | null,
  note?: string | null,
): string {
  const label = `Suivi : ${OUTCOME_LABELS[outcome]}${
    channel ? ` (${CHANNEL_LABELS[channel]})` : ""
  }.`;
  const text = note?.trim();
  return text ? `${label} ${text}` : label;
}
