/**
 * Suivi des demandes, côté admin : coordonnées de l'élève, lien WhatsApp, et
 * file « à traiter ».
 *
 * Contrat backend :
 * - `GET /admin/cases/:id` → `studentContact` (jamais dans la liste) ;
 * - `POST /admin/cases/:id/follow-up` `{ outcome, channel?, note? }` → le
 *   dossier relu ;
 * - `GET /admin/cases?followUp=…` et `summary.followUp` → les files.
 */

export type FollowUpOutcome =
  | 'contacted'
  | 'qualified'
  | 'converted'
  | 'lost'
  | 'reopened';

export type ContactChannel = 'whatsapp' | 'phone' | 'email';

export const CONTACT_CHANNELS: readonly ContactChannel[] = [
  'whatsapp',
  'phone',
  'email',
];

/** Les files proposées dans le filtre « Suivi ». */
export const FOLLOW_UP_QUEUES = [
  'todo',
  'overdue',
  'backlog',
  'contacted',
  'qualified',
  'converted',
  'lost',
] as const;
export type FollowUpQueue = (typeof FOLLOW_UP_QUEUES)[number];

export function isFollowUpQueue(value: unknown): value is FollowUpQueue {
  return (FOLLOW_UP_QUEUES as readonly unknown[]).includes(value);
}

/** La file demandée par l'adresse (`/cases?followUp=overdue`, lien du rappel). */
export function followUpFromSearch(search: string): FollowUpQueue | '' {
  const value = new URLSearchParams(search).get('followUp');
  return isFollowUpQueue(value) ? value : '';
}

export interface StudentContact {
  phone: string | null;
  whatsApp: string | null;
  countryOfResidence: string | null;
  guardianName: string | null;
  guardianContact: string | null;
}

export interface CaseFollowUpFields {
  createdAt?: string;
  leadTag?: string | null;
  firstContactAt?: string | null;
  lastContactAt?: string | null;
  lastContactByName?: string | null;
}

/**
 * Indicatif et longueurs d'un numéro national, pour les pays où vivent les
 * élèves. Un numéro saisi SANS indicatif depuis un autre pays est affiché sans
 * lien plutôt que d'ouvrir la discussion d'un inconnu.
 */
const NATIONAL_NUMBERS: Record<string, { dial: string; lengths: number[] }> = {
  BE: { dial: '32', lengths: [8, 9] },
  BF: { dial: '226', lengths: [8] },
  BJ: { dial: '229', lengths: [8, 10] },
  CD: { dial: '243', lengths: [9] },
  CG: { dial: '242', lengths: [9] },
  CH: { dial: '41', lengths: [9] },
  CI: { dial: '225', lengths: [10] },
  CM: { dial: '237', lengths: [9] },
  DZ: { dial: '213', lengths: [9] },
  FR: { dial: '33', lengths: [9] },
  GA: { dial: '241', lengths: [8] },
  GH: { dial: '233', lengths: [9] },
  GN: { dial: '224', lengths: [9] },
  MA: { dial: '212', lengths: [9] },
  ML: { dial: '223', lengths: [8] },
  NE: { dial: '227', lengths: [8] },
  NG: { dial: '234', lengths: [10] },
  SN: { dial: '221', lengths: [9] },
  TD: { dial: '235', lengths: [8] },
  TG: { dial: '228', lengths: [8] },
  TN: { dial: '216', lengths: [8] },
};

/**
 * « +33 06 12 … » : l'app colle l'indicatif devant la saisie, zéro compris. Il
 * ne tombe que si le numéro est trop long d'un chiffre : en Côte d'Ivoire, au
 * Congo ou au Bénin, il fait partie du numéro.
 */
function withoutTrunkZero(digits: string): string {
  const country = Object.values(NATIONAL_NUMBERS).find(({ dial }) =>
    digits.startsWith(dial),
  );
  if (!country) return digits;
  const national = digits.slice(country.dial.length);
  return national.startsWith('0') &&
    !country.lengths.includes(national.length) &&
    country.lengths.includes(national.length - 1)
    ? country.dial + national.slice(1)
    : digits;
}

/** Le numéro au format de `wa.me` (chiffres, indicatif compris), ou `null`. */
export function internationalDigits(
  raw: string | null | undefined,
  countryCode?: string | null,
): string | null {
  const text = raw?.trim() ?? '';
  const digits = text.replace(/\D/g, '');
  if (!digits) return null;
  const plausible = (value: string) =>
    /^[1-9]\d{7,14}$/.test(value) ? value : null;
  if (text.startsWith('+')) return plausible(withoutTrunkZero(digits));
  if (digits.startsWith('00')) {
    return plausible(withoutTrunkZero(digits.slice(2)));
  }

  const country = NATIONAL_NUMBERS[countryCode?.trim().toUpperCase() ?? ''];
  if (!country) return null;
  if (country.lengths.includes(digits.length)) return country.dial + digits;
  // « 06 12 … » : le zéro de tête tombe derrière l'indicatif.
  if (
    digits.startsWith('0') &&
    country.lengths.includes(digits.length - 1)
  ) {
    return country.dial + digits.slice(1);
  }
  if (
    digits.startsWith(country.dial) &&
    country.lengths.includes(digits.length - country.dial.length)
  ) {
    return digits;
  }
  return null;
}

export interface ContactGreetingInput {
  studentName: string;
  referenceCode: string;
  title?: string | null;
  preferredLanguage?: string | null;
}

/**
 * Message prérempli : qui écrit et pour quelle demande. L'élève ne connaît pas
 * le numéro qui lui écrit ; la référence lui prouve que c'est bien KPB. Ni
 * « tu » ni « vous » : le compte peut être celui d'un parent.
 */
export function contactGreeting(input: ContactGreetingInput): string {
  const firstName = input.studentName.trim().split(/\s+/)[0] ?? '';
  const title = input.title?.trim();
  const about = `${input.referenceCode}${title ? ` (${title})` : ''}`;
  return input.preferredLanguage?.toLowerCase().startsWith('en')
    ? `Hello${firstName ? ` ${firstName}` : ''}, this is KPB Education, about request ${about}.`
    : `Bonjour${firstName ? ` ${firstName}` : ''}, ici KPB Education, au sujet de la demande ${about}.`;
}

/** Lien WhatsApp vers l'élève, ou `null` si le numéro n'est pas sûr. */
export function studentWhatsAppUrl(
  contact: StudentContact | null | undefined,
  message: string,
): string | null {
  if (!contact) return null;
  const digits =
    internationalDigits(contact.whatsApp, contact.countryOfResidence) ??
    internationalDigits(contact.phone, contact.countryOfResidence);
  return digits
    ? `https://wa.me/${digits}?text=${encodeURIComponent(message)}`
    : null;
}

const UNTOUCHED_STATUSES = ['submitted', 'counselor_assigned'];
const HOUR_MS = 60 * 60 * 1000;

export type FollowUpBadge =
  | { kind: 'waiting'; hours: number; overdue: boolean }
  | { kind: 'tagged'; tag: 'qualified' | 'converted' | 'lost' }
  | { kind: 'contacted' }
  | null;

/** La pastille de suivi d'une ligne. `null` : rien d'utile à dire. */
export function followUpBadge(
  item: CaseFollowUpFields & { status: string },
  now: Date,
): FollowUpBadge {
  if (
    item.leadTag === 'qualified' ||
    item.leadTag === 'converted' ||
    item.leadTag === 'lost'
  ) {
    return { kind: 'tagged', tag: item.leadTag };
  }
  if (item.firstContactAt) return { kind: 'contacted' };
  const createdAt = item.createdAt ? Date.parse(item.createdAt) : Number.NaN;
  if (!UNTOUCHED_STATUSES.includes(item.status) || Number.isNaN(createdAt)) {
    return null;
  }
  const hours = Math.max(0, Math.floor((now.getTime() - createdAt) / HOUR_MS));
  return { kind: 'waiting', hours, overdue: hours >= 24 };
}

/** « 5 h », puis « 3 j » : la durée courte des pastilles. */
export function shortDuration(hours: number, locale: string): string {
  if (hours < 48) return `${hours} h`;
  return `${Math.floor(hours / 24)} ${locale === 'en' ? 'd' : 'j'}`;
}

/** « Remettre à traiter » n'annule qu'un clic : ensuite, c'est le statut. */
export function canReopen(
  item: CaseFollowUpFields & { status: string },
): boolean {
  const handled =
    !!item.firstContactAt ||
    ['qualified', 'converted', 'lost'].includes(item.leadTag ?? '');
  return handled && [...UNTOUCHED_STATUSES, 'in_progress'].includes(item.status);
}

export function followUpPath(caseId: string): string {
  return `/admin/cases/${encodeURIComponent(caseId)}/follow-up`;
}

export function followUpBody(
  outcome: FollowUpOutcome,
  channel: ContactChannel,
  note: string,
): Record<string, string> {
  const trimmed = note.trim().slice(0, FOLLOW_UP_NOTE_MAX_LENGTH);
  return {
    outcome,
    ...(outcome === 'lost' || outcome === 'reopened' ? {} : { channel }),
    ...(trimmed ? { note: trimmed } : {}),
  };
}

/** Le serveur refuse une note plus longue. */
export const FOLLOW_UP_NOTE_MAX_LENGTH = 1000;
