// ─────────────────────────────────────────────────────────────────────────────
// Refus de visa étudiant selon le pays de l'élève, servis par `/config/app`.
//
// Certaines destinations refusent le visa étudiant à des NATIONALITÉS entières,
// ou aux personnes qui VIVENT dans certains pays, quel que soit leur dossier.
// Le quiz d'éligibilité d'une fiche pays ne regardait que le diplôme, la langue
// et le budget : il pouvait dire « Tu es éligible ! » à un élève dont la demande
// est refusée d'avance. Cette table l'en empêche (build 60).
//
// UNE table pour toutes les destinations. Elle généralise l'avis des fiches
// États-Unis (décision du propriétaire du 17/10/2026) : l'ancienne clé
// `usVisaSuspension`, que lisent les builds jusqu'à la 59 et le bot de la
// communauté, est DÉRIVÉE de l'entrée `usa` (voir `us-visa-suspension.ts`).
//
// ## Les sources officielles
//
// **États-Unis** (nationalité), relu le 25/12/2026. Proclamation
// présidentielle 10998 du 16/12/2025 (« Restricting and Limiting the Entry of
// Foreign Nationals to Protect the Security of the United States »), en vigueur
// le 1/1/2026 à 0 h 01 (heure de l'Est), texte officiel :
// www.govinfo.gov/content/pkg/DCPD-202501199/html/DCPD-202501199.htm (sans
// schéma ici : ce lien documente, l'app ne l'ouvre pas)
//   - sec. 2, suspension totale maintenue : 12 pays ;
//   - sec. 3, suspension partielle maintenue, dont les visas F, M et J hérités de
//     la proclamation 10949 : 4 pays ;
//   - sec. 4, suspension totale nouvelle : 7 pays ;
//   - sec. 5, suspension partielle nouvelle « B-1, B-2, B-1/B-2, F, M, and J » :
//     15 pays. Le Turkménistan n'en est PAS : ses visas F, M et J sont rétablis.
// La page du Département d'État que l'app ouvre résume la même proclamation et
// cite les mêmes 38 pays.
// Par décision du propriétaire, la liste est COMPLÈTE depuis le 25/12/2026 (13
// pays le 17/10/2026). Elle suit l'ordre alphabétique français : l'app affiche
// l'ordre servi, et à 38 noms l'élève doit pouvoir chercher le sien.
// Hors de la liste : les titulaires d'un document de voyage de l'Autorité
// palestinienne, suspendus eux aussi. C'est un document, pas une nationalité.
//
// **Royaume-Uni** (nationalité), relu le 25/12/2026. « Visa brake: changes to
// the UK visa system » : depuis le 26/03/2026, les demandes de visa Student
// déposées hors du Royaume-Uni sont refusées aux ressortissants d'Afghanistan,
// de Birmanie, du Cameroun et du Soudan, même avec un CAS. Seule compte la
// nationalité PRINCIPALE donnée sur le formulaire. Aucune date de fin.
//
// **Canada** (pays de RÉSIDENCE, pas la nationalité), relu le 25/12/2026. Mesures
// spéciales Ebola : aucune demande approuvée, permis d'études compris, pour les
// personnes qui vivent en RD Congo, au Soudan du Sud ou en Ouganda. Du
// 27/05/2026 au 25/02/2027, une date déjà repoussée une fois.
//
// **Émirats arabes unis** (nationalité), relu le 25/12/2026, agence officielle
// WAM : nouveaux visas suspendus depuis le 06/06/2026 pour les ressortissants de
// RD Congo et du Soudan du Sud. La mesure visant l'Ouganda a été levée le
// 11/11/2026. Aucune date de fin.
//
// ## Pilotable sans build
//
// Par destination, trois variables d'environnement (préfixes `KPB_US_`,
// `KPB_UK_`, `KPB_CANADA_`, `KPB_UAE_`) :
//   - `…VISA_SUSPENDED_COUNTRIES` : codes ISO 3166-1 alpha-2 séparés par des
//     virgules (`BF,ML,NE`). Vide ou absente : la liste vérifiée ci-dessous.
//     `none` : aucun refus, le quiz donne son verdict normalement ;
//   - `…VISA_SUSPENSION_VERIFIED_AT` : le jour de la vérification (`AAAA-MM-JJ`) ;
//   - `…VISA_SUSPENSION_SOURCE_URL` : la page officielle (https).
// Et pour le Canada, seul à annoncer une fin, `KPB_CANADA_VISA_SUSPENSION_ENDS_AT`
// (`AAAA-MM-JJ`, ou `none`).
//
// L'app embarque les mêmes listes pour un serveur plus ancien ou injoignable.
// Les deux copies sont tenues ensemble par
// `contracts/fixtures/student-visa-restrictions-v1.fixture.json`, que le spec
// d'ici et `test/core/models/student_visa_restriction_test.dart` comparent
// chacun à leur défaut.
// ─────────────────────────────────────────────────────────────────────────────

/** Ce que la destination regarde : la nationalité, ou le pays où l'on vit. */
export type VisaRestrictionBasis = 'nationality' | 'residence';

export type VisaRestrictedCountry = { code: string; nameFr: string; nameEn: string };

export type StudentVisaRestriction = {
  /** La destination, par son identifiant de catalogue (`usa`, `gbr`…). */
  destinationId: string;
  basis: VisaRestrictionBasis;
  /** Vide = aucun refus : l'app ne montre rien et ne demande rien. */
  countries: VisaRestrictedCountry[];
  /** Jour nu `AAAA-MM-JJ`, ou `null` quand la liste personnalisée n'en donne pas. */
  lastVerifiedAt: string | null;
  /** Dernier jour ANNONCÉ de la mesure, ou `null` si la source n'en donne pas. */
  endsAt: string | null;
  /** La page officielle, en français quand elle existe. */
  sourceUrl: string;
  /** La même page en anglais, seulement quand son adresse est différente. */
  sourceUrlEn: string | null;
};

export type VisaRestrictionEnv = {
  countries?: string;
  verifiedAt?: string;
  sourceUrl?: string;
  endsAt?: string;
};

export type RestrictedDestinationId = 'usa' | 'gbr' | 'can' | 'are';

type VisaRestrictionDefault = {
  basis: VisaRestrictionBasis;
  countries: readonly string[];
  lastVerifiedAt: string;
  endsAt: string | null;
  sourceUrl: string;
  sourceUrlEn: string | null;
};

/** Les listes vérifiées, dans l'ordre où elles sont servies. */
const DEFAULTS: Readonly<Record<RestrictedDestinationId, VisaRestrictionDefault>> = {
  usa: {
    basis: 'nationality',
    countries: [
      'AF', // Afghanistan — sec. 2 (totale)
      'AO', // Angola — sec. 5 (F, M, J)
      'AG', // Antigua-et-Barbuda — sec. 5 (F, M, J)
      'BJ', // Bénin — sec. 5 (F, M, J)
      'MM', // Birmanie — sec. 2 (totale)
      'BF', // Burkina Faso — sec. 4 (totale)
      'BI', // Burundi — sec. 3 (partielle maintenue, F, M, J)
      'CG', // Congo — sec. 2 (totale)
      'CI', // Côte d'Ivoire — sec. 5 (F, M, J)
      'CU', // Cuba — sec. 3 (partielle maintenue, F, M, J)
      'DM', // Dominique — sec. 5 (F, M, J)
      'ER', // Érythrée — sec. 2 (totale)
      'GA', // Gabon — sec. 5 (F, M, J)
      'GM', // Gambie — sec. 5 (F, M, J)
      'GQ', // Guinée équatoriale — sec. 2 (totale)
      'HT', // Haïti — sec. 2 (totale)
      'IR', // Iran — sec. 2 (totale)
      'LA', // Laos — sec. 4 (totale)
      'LY', // Libye — sec. 2 (totale)
      'MW', // Malawi — sec. 5 (F, M, J)
      'ML', // Mali — sec. 4 (totale)
      'MR', // Mauritanie — sec. 5 (F, M, J)
      'NE', // Niger — sec. 4 (totale)
      'NG', // Nigeria — sec. 5 (F, M, J)
      'SN', // Sénégal — sec. 5 (F, M, J)
      'SL', // Sierra Leone — sec. 4 (totale)
      'SO', // Somalie — sec. 2 (totale)
      'SD', // Soudan — sec. 2 (totale)
      'SS', // Soudan du Sud — sec. 4 (totale)
      'SY', // Syrie — sec. 4 (totale)
      'TZ', // Tanzanie — sec. 5 (F, M, J)
      'TD', // Tchad — sec. 2 (totale)
      'TG', // Togo — sec. 3 (partielle maintenue, F, M, J)
      'TO', // Tonga — sec. 5 (F, M, J)
      'VE', // Venezuela — sec. 3 (partielle maintenue, F, M, J)
      'YE', // Yémen — sec. 2 (totale)
      'ZM', // Zambie — sec. 5 (F, M, J)
      'ZW', // Zimbabwe — sec. 5 (F, M, J)
    ],
    lastVerifiedAt: '2026-12-25',
    endsAt: null,
    sourceUrl:
      'https://travel.state.gov/content/travel/en/News/visas-news/' +
      'suspension-of-visa-issuance-to-foreign-nationals-to-protect-the-security-of-the-united-states.html',
    sourceUrlEn: null,
  },
  gbr: {
    basis: 'nationality',
    countries: ['AF', 'CM', 'MM', 'SD'],
    lastVerifiedAt: '2026-12-25',
    endsAt: null,
    sourceUrl: 'https://www.gov.uk/guidance/visa-brake-changes-to-the-uk-visa-system',
    sourceUrlEn: null,
  },
  can: {
    basis: 'residence',
    countries: ['CD', 'SS', 'UG'],
    lastVerifiedAt: '2026-12-25',
    endsAt: '2027-02-25',
    sourceUrl:
      'https://www.canada.ca/fr/immigration-refugies-citoyennete/services/' +
      'mesures-speciales/ebola-2026.html',
    sourceUrlEn:
      'https://www.canada.ca/en/immigration-refugees-citizenship/services/' +
      'special-measures/ebola-2026.html',
  },
  are: {
    basis: 'nationality',
    countries: ['CD', 'SS'],
    lastVerifiedAt: '2026-12-25',
    endsAt: null,
    sourceUrl:
      'https://www.wam.ae/en/article/' +
      'c37a8hx-uae-eases-precautionary-entry-measures-for-ugandan',
    sourceUrlEn: null,
  },
};

/**
 * Les noms affichés, par code. Un code absent de cette table reste servi, avec
 * le code pour nom : l'app compare les codes, et l'exploitation voit le code nu
 * dans `curl /config/app` — signe qu'il faut compléter la table.
 */
const COUNTRY_NAMES: Readonly<Record<string, { fr: string; en: string }>> = {
  AF: { fr: 'Afghanistan', en: 'Afghanistan' },
  AG: { fr: 'Antigua-et-Barbuda', en: 'Antigua and Barbuda' },
  AO: { fr: 'Angola', en: 'Angola' },
  BF: { fr: 'Burkina Faso', en: 'Burkina Faso' },
  BI: { fr: 'Burundi', en: 'Burundi' },
  BJ: { fr: 'Bénin', en: 'Benin' },
  CD: { fr: 'République démocratique du Congo', en: 'Democratic Republic of the Congo' },
  CF: { fr: 'République centrafricaine', en: 'Central African Republic' },
  CG: { fr: 'Congo', en: 'Republic of the Congo' },
  CI: { fr: 'Côte d\'Ivoire', en: 'Côte d\'Ivoire' },
  CM: { fr: 'Cameroun', en: 'Cameroon' },
  CU: { fr: 'Cuba', en: 'Cuba' },
  CV: { fr: 'Cap-Vert', en: 'Cabo Verde' },
  DJ: { fr: 'Djibouti', en: 'Djibouti' },
  DM: { fr: 'Dominique', en: 'Dominica' },
  ER: { fr: 'Érythrée', en: 'Eritrea' },
  GA: { fr: 'Gabon', en: 'Gabon' },
  GH: { fr: 'Ghana', en: 'Ghana' },
  GM: { fr: 'Gambie', en: 'The Gambia' },
  GN: { fr: 'Guinée', en: 'Guinea' },
  GQ: { fr: 'Guinée équatoriale', en: 'Equatorial Guinea' },
  GW: { fr: 'Guinée-Bissau', en: 'Guinea-Bissau' },
  HT: { fr: 'Haïti', en: 'Haiti' },
  IR: { fr: 'Iran', en: 'Iran' },
  KM: { fr: 'Comores', en: 'Comoros' },
  LA: { fr: 'Laos', en: 'Laos' },
  LR: { fr: 'Liberia', en: 'Liberia' },
  LY: { fr: 'Libye', en: 'Libya' },
  MA: { fr: 'Maroc', en: 'Morocco' },
  MG: { fr: 'Madagascar', en: 'Madagascar' },
  ML: { fr: 'Mali', en: 'Mali' },
  MM: { fr: 'Birmanie', en: 'Myanmar' },
  MR: { fr: 'Mauritanie', en: 'Mauritania' },
  MW: { fr: 'Malawi', en: 'Malawi' },
  NE: { fr: 'Niger', en: 'Niger' },
  NG: { fr: 'Nigeria', en: 'Nigeria' },
  RW: { fr: 'Rwanda', en: 'Rwanda' },
  SD: { fr: 'Soudan', en: 'Sudan' },
  SL: { fr: 'Sierra Leone', en: 'Sierra Leone' },
  SN: { fr: 'Sénégal', en: 'Senegal' },
  SO: { fr: 'Somalie', en: 'Somalia' },
  SS: { fr: 'Soudan du Sud', en: 'South Sudan' },
  SY: { fr: 'Syrie', en: 'Syria' },
  TD: { fr: 'Tchad', en: 'Chad' },
  TG: { fr: 'Togo', en: 'Togo' },
  TN: { fr: 'Tunisie', en: 'Tunisia' },
  TO: { fr: 'Tonga', en: 'Tonga' },
  TZ: { fr: 'Tanzanie', en: 'Tanzania' },
  UG: { fr: 'Ouganda', en: 'Uganda' },
  VE: { fr: 'Venezuela', en: 'Venezuela' },
  YE: { fr: 'Yémen', en: 'Yemen' },
  ZM: { fr: 'Zambie', en: 'Zambia' },
  ZW: { fr: 'Zimbabwe', en: 'Zimbabwe' },
};

/**
 * Lit la configuration d'une destination. Toute valeur illisible retombe sur le
 * défaut vérifié, jamais sur « aucun refus » : une faute de frappe dans une
 * variable ne doit pas rendre « éligible » un élève dont la demande est refusée.
 * Seul `none` retire la liste.
 */
export function studentVisaRestrictionConfig(
  destinationId: RestrictedDestinationId,
  env: VisaRestrictionEnv = {},
): StudentVisaRestriction {
  const fallback = DEFAULTS[destinationId];
  const none = isNone(env.countries);
  const parsed = none ? [] : parseCountryCodes(env.countries ?? '');
  const custom = none || parsed.length > 0;
  const sourceUrl = httpsUrl(env.sourceUrl);
  return {
    destinationId,
    basis: fallback.basis,
    countries: (custom ? parsed : fallback.countries).map((code) => ({
      code,
      nameFr: COUNTRY_NAMES[code]?.fr ?? code,
      nameEn: COUNTRY_NAMES[code]?.en ?? code,
    })),
    // Une liste personnalisée sans dates n'hérite PAS de celles du défaut :
    // personne n'a vérifié cette liste-là ce jour-là, ni sa fin annoncée.
    lastVerifiedAt: isoDay(env.verifiedAt) ?? (custom ? null : fallback.lastVerifiedAt),
    endsAt: isNone(env.endsAt)
      ? null
      : (isoDay(env.endsAt) ?? (custom ? null : fallback.endsAt)),
    sourceUrl: sourceUrl ?? fallback.sourceUrl,
    // Une adresse posée à la main vaut pour les deux langues : garder l'ancienne
    // page anglaise à côté montrerait deux sources qui ne disent pas la même chose.
    sourceUrlEn: sourceUrl ? null : fallback.sourceUrlEn,
  };
}

/**
 * Toutes les destinations, toujours : une mesure levée est servie avec une liste
 * VIDE, pas retirée. L'app garde sa liste embarquée pour une destination absente.
 */
export function studentVisaRestrictionsConfig(
  env: Partial<Record<RestrictedDestinationId, VisaRestrictionEnv>> = {},
): StudentVisaRestriction[] {
  return (Object.keys(DEFAULTS) as RestrictedDestinationId[]).map((id) =>
    studentVisaRestrictionConfig(id, env[id]),
  );
}

function isNone(value: string | undefined): boolean {
  return value?.trim().toLowerCase() === 'none';
}

/** `bf, ML ,ne,xx1` → `['BF','ML','NE']` : deux lettres, dédoublonnées. */
function parseCountryCodes(raw: string): string[] {
  const seen = new Set<string>();
  for (const entry of raw.split(',')) {
    const code = entry.trim().toUpperCase();
    if (/^[A-Z]{2}$/.test(code)) seen.add(code);
  }
  return [...seen];
}

function isoDay(value: string | undefined): string | null {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(value?.trim() ?? '');
  if (!match) return null;
  const [year, month, day] = match.slice(1).map(Number);
  const probe = new Date(Date.UTC(year, month - 1, day));
  return probe.getUTCFullYear() === year &&
    probe.getUTCMonth() === month - 1 &&
    probe.getUTCDate() === day
    ? match[0]
    : null;
}

function httpsUrl(value: string | undefined): string | null {
  const raw = value?.trim();
  if (!raw) return null;
  try {
    const url = new URL(raw);
    if (url.protocol !== 'https:' || url.username || url.password) return null;
    return url.toString();
  } catch {
    return null;
  }
}
