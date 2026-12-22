import { readFileSync } from 'node:fs';
import { join } from 'node:path';

import { describe, expect, it } from 'vitest';

import {
  FOLLOW_UP_QUEUES,
  canReopen,
  contactGreeting,
  followUpBadge,
  followUpBody,
  followUpFromSearch,
  internationalDigits,
  shortDuration,
  studentWhatsAppUrl,
  type StudentContact,
} from './case-follow-up';

const contact = (over: Partial<StudentContact> = {}): StudentContact => ({
  phone: null,
  whatsApp: null,
  countryOfResidence: null,
  guardianName: null,
  guardianContact: null,
  ...over,
});

describe('internationalDigits — jamais la discussion d’un inconnu', () => {
  it('garde un numéro déjà international', () => {
    expect(internationalDigits('+227 90 00 00 99')).toBe('22790000099');
    expect(internationalDigits('00227 90-00-00-99')).toBe('22790000099');
    // L'app colle l'indicatif devant la saisie : « +33 » puis « 06 12 … ».
    expect(internationalDigits('+33 06 12 34 56 78')).toBe('33612345678');
    expect(internationalDigits('0033 06 12 34 56 78')).toBe('33612345678');
    expect(internationalDigits('+212 06 12 34 56 78')).toBe('212612345678');
    expect(internationalDigits('+234 08031234567')).toBe('2348031234567');
    // Ici le zéro fait partie du numéro.
    expect(internationalDigits('+225 07 01 02 03 04')).toBe('2250701020304');
    expect(internationalDigits('+242 06 123 45 67')).toBe('242061234567');
    expect(internationalDigits('+229 01 97 00 00 00')).toBe('2290197000000');
  });

  it('complète un numéro local avec l’indicatif du pays', () => {
    expect(internationalDigits('90 00 00 99', 'ne')).toBe('22790000099');
    expect(internationalDigits('06 12 34 56 78', 'FR')).toBe('33612345678');
    // La Côte d'Ivoire garde son zéro : il fait partie du numéro.
    expect(internationalDigits('07 01 02 03 04', 'CI')).toBe('2250701020304');
    expect(internationalDigits('22790000099', 'NE')).toBe('22790000099');
  });

  it('refuse ce qui n’est pas sûr', () => {
    expect(internationalDigits('90000099')).toBeNull();
    expect(internationalDigits('90000099', 'XX')).toBeNull();
    expect(internationalDigits('1234', 'NE')).toBeNull();
    expect(internationalDigits('+0', 'NE')).toBeNull();
    expect(internationalDigits('', 'NE')).toBeNull();
    expect(internationalDigits(null)).toBeNull();
  });
});

describe('studentWhatsAppUrl', () => {
  it('préfère WhatsApp, puis le téléphone, et encode le message', () => {
    expect(
      studentWhatsAppUrl(contact({ whatsApp: '+22790000098', phone: '+22790000099' }), 'Bonjour & à bientôt'),
    ).toBe('https://wa.me/22790000098?text=Bonjour%20%26%20%C3%A0%20bient%C3%B4t');
    expect(studentWhatsAppUrl(contact({ phone: '+22790000099' }), 'x')).toBe(
      'https://wa.me/22790000099?text=x',
    );
  });

  it('pas de lien sans numéro sûr, ni avec un backend antérieur', () => {
    expect(studentWhatsAppUrl(contact({ phone: '90000099' }), 'x')).toBeNull();
    expect(studentWhatsAppUrl(null, 'x')).toBeNull();
  });
});

describe('contactGreeting', () => {
  it('donne la référence, dans la langue de l’élève', () => {
    const base = { studentName: ' Awa Diallo', referenceCode: 'KPB-2026-042', title: 'Master droit' };
    expect(contactGreeting(base)).toBe(
      'Bonjour Awa, ici KPB Education, au sujet de la demande KPB-2026-042 (Master droit).',
    );
    expect(contactGreeting({ ...base, preferredLanguage: 'en', title: null })).toBe(
      'Hello Awa, this is KPB Education, about request KPB-2026-042.',
    );
  });
});

describe('followUpBadge', () => {
  const now = new Date('2026-12-22T12:00:00Z');
  const item = (over = {}) => ({
    status: 'counselor_assigned',
    createdAt: '2026-12-22T07:00:00Z',
    leadTag: 'to_follow_up',
    firstContactAt: null,
    ...over,
  });

  it('compte l’attente, en retard à partir de 24 h', () => {
    expect(followUpBadge(item(), now)).toEqual({ kind: 'waiting', hours: 5, overdue: false });
    expect(followUpBadge(item({ createdAt: '2026-12-21T12:00:00Z' }), now)).toEqual({
      kind: 'waiting',
      hours: 24,
      overdue: true,
    });
  });

  it('contacté, classé, ou déjà avancé : plus d’attente', () => {
    expect(followUpBadge(item({ firstContactAt: '2026-12-22T08:00:00Z' }), now)).toEqual({ kind: 'contacted' });
    expect(followUpBadge(item({ leadTag: 'converted' }), now)).toEqual({ kind: 'tagged', tag: 'converted' });
    expect(followUpBadge(item({ status: 'documents_needed' }), now)).toBeNull();
    expect(followUpBadge(item({ createdAt: undefined }), now)).toBeNull();
  });

  it('durée courte', () => {
    expect(shortDuration(30, 'fr')).toBe('30 h');
    expect(shortDuration(75, 'fr')).toBe('3 j');
    expect(shortDuration(75, 'en')).toBe('3 d');
  });
});

describe('actions', () => {
  it('le canal ne part que pour un vrai contact ; une note vide n’est pas envoyée', () => {
    expect(followUpBody('contacted', 'phone', '  ')).toEqual({ outcome: 'contacted', channel: 'phone' });
    expect(followUpBody('lost', 'phone', ' Injoignable ')).toEqual({ outcome: 'lost', note: 'Injoignable' });
  });

  it('« Remettre à traiter » : seulement après une action, et avant que le dossier avance', () => {
    expect(canReopen({ status: 'counselor_assigned', firstContactAt: null })).toBe(false);
    expect(canReopen({ status: 'in_progress', firstContactAt: '2026-12-22T08:00:00Z' })).toBe(true);
    expect(canReopen({ status: 'documents_needed', firstContactAt: '2026-12-22T08:00:00Z' })).toBe(false);
  });

  it('l’adresse du rappel ouvre une file connue, rien d’autre', () => {
    expect(followUpFromSearch('?followUp=overdue')).toBe('overdue');
    expect(followUpFromSearch('?followUp=<script>')).toBe('');
    expect(followUpFromSearch('')).toBe('');
  });
});

describe('contrat avec le backend', () => {
  it('les files sont celles du serveur, qui refuse toute autre valeur', () => {
    const source = readFileSync(
      join(__dirname, '../../backend/src/modules/cases/case-follow-up.ts'),
      'utf8',
    );
    const block = /FOLLOW_UP_QUEUES = \[([\s\S]*?)\] as const/.exec(source)?.[1] ?? '';
    expect([...block.matchAll(/"(\w+)"/g)].map((m) => m[1])).toEqual([...FOLLOW_UP_QUEUES]);
  });
});
