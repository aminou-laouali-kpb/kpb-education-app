import {
  corrigerFichesPays,
  COUNTRY_COPY_FIXES,
  COUNTRY_QUIZ_FIXES,
  type ClientPays,
  type ValeurDeFiche,
} from './country-copy-fix';
import { studentVisaRestrictionsConfig } from '../config/student-visa-restrictions';
import { TEXTES_SERVIS_2026_12_26 } from './data/country-copy.served-2026-12-26';
import { M5_COUNTRY_SEEDS } from './data/m5-countries.seed';
import { SENEGAL_COUNTRY } from './data/senegal.seed';

type Ligne = Record<string, unknown>;

const FICHES: Ligne[] = [
  ...(M5_COUNTRY_SEEDS as unknown as Ligne[]),
  { id: 'senegal', ...SENEGAL_COUNTRY },
];
const PAYS = [...new Set(COUNTRY_COPY_FIXES.map((f) => f.pays))];
const LANGUES = ['Fr', 'En'] as const;

/// Les tables « Country » et « CountryEligibilityQuiz » en mémoire, avec la
/// sémantique d'égalité de Prisma : date par sa valeur, tableau élément par
/// élément, null distinct de '', JSON comparé en entier.
function base(lignes: Ligne[], quiz: Ligne[] = anciensQuiz()) {
  const table = new Map(lignes.map((l) => [l.id as string, { ...l }]));
  const tableQuiz = new Map(
    quiz.map((q) => [q.countryId as string, structuredClone(q)]),
  );
  const cle = (v: unknown) =>
    JSON.stringify(v instanceof Date ? v.toISOString() : (v ?? null));
  const db: ClientPays = {
    country: {
      findUnique: async ({ where }) => {
        const l = table.get(where.id);
        return l ? { ...l } : null;
      },
      updateMany: async ({ where, data }) => {
        const l = table.get(where.id as string);
        if (!l) return { count: 0 };
        for (const [col, attendu] of Object.entries(where)) {
          const v =
            attendu !== null &&
            typeof attendu === 'object' &&
            'equals' in (attendu as object)
              ? (attendu as { equals: unknown }).equals
              : attendu;
          if (cle(l[col]) !== cle(v)) return { count: 0 };
        }
        Object.assign(l, data);
        return { count: 1 };
      },
    },
    countryEligibilityQuiz: {
      findUnique: async ({ where }) => {
        const q = tableQuiz.get(where.countryId);
        return q ? structuredClone(q) : null;
      },
      updateMany: async ({ where, data }) => {
        const q = tableQuiz.get(where.countryId as string);
        if (!q) return { count: 0 };
        for (const col of ['questions', 'verdicts'] as const) {
          const { equals } = where[col] as { equals: unknown };
          if (cle(q[col]) !== cle(equals)) return { count: 0 };
        }
        Object.assign(q, structuredClone(data));
        return { count: 1 };
      },
    },
  };
  return { db, table, tableQuiz };
}

function anciennesLignes(): Ligne[] {
  return PAYS.map((id) =>
    COUNTRY_COPY_FIXES.filter((f) => f.pays === id).reduce<Ligne>(
      (l, f) => ({ ...l, [f.colonne]: f.ancien }),
      { id },
    ),
  );
}

/// Le quiz neuf de chaque pays, où l'on remet les anciens textes servis.
function anciensQuiz(): Ligne[] {
  return M5_COUNTRY_SEEDS.map(({ id, quiz }) => {
    const q = structuredClone(quiz) as unknown as {
      questions: Ligne[];
      verdicts: Record<string, Ligne>;
    };
    for (const f of COUNTRY_QUIZ_FIXES.filter((x) => x.pays === id)) {
      const [, bloc, cle, champ] = f.colonne.split('.');
      const objet =
        bloc === 'questions'
          ? q.questions.find((x) => x.id === cle)!
          : q.verdicts[cle];
      objet[champ] = f.ancien;
    }
    return { countryId: id, ...q };
  });
}

const texte = (v: ValeurDeFiche | unknown) =>
  Array.isArray(v) ? v.join(' | ') : typeof v === 'string' ? v : '';

describe('correction des fiches pays en base (24/12/2026)', () => {
  it('couvre les 11 pays, et chaque champ change vraiment', () => {
    expect(PAYS.sort()).toEqual(
      ['are', 'bel', 'can', 'deu', 'esp', 'fra', 'gbr', 'mar', 'senegal', 'tur', 'usa'].sort(),
    );
    for (const f of COUNTRY_COPY_FIXES) {
      expect(f.nouveau).not.toEqual(f.ancien);
      expect([f.pays, f.colonne, f.nouveau]).not.toContain(null);
    }
  });

  it('réécrit l’ancien texte servi, puis ne trouve plus rien à faire', async () => {
    const { db, table, tableQuiz } = base(anciennesLignes());
    const premier = await corrigerFichesPays(db);
    expect(premier.every((r) => r.etat === 'réécrit')).toBe(true);
    for (const f of COUNTRY_COPY_FIXES) {
      expect(table.get(f.pays)![f.colonne]).toEqual(f.nouveau);
    }
    // Le quiz entier redevient celui du seed : rien d'autre n'a bougé.
    for (const { id, quiz } of M5_COUNTRY_SEEDS) {
      expect(tableQuiz.get(id)).toEqual({ countryId: id, ...quiz });
    }
    const second = await corrigerFichesPays(db);
    expect(second.every((r) => r.etat === 'à jour')).toBe(true);
  });

  it('production au 26/12/2026 : seules les notes Canada et Émirats changent', async () => {
    const lignes = FICHES.map((c) => ({
      ...c,
      lastVerifiedAt: new Date(c.lastVerifiedAt as string),
      ...TEXTES_SERVIS_2026_12_26[c.id as string],
    }));
    const quiz = M5_COUNTRY_SEEDS.map((c) => ({ countryId: c.id, ...c.quiz }));
    const { db, table } = base(lignes, quiz);
    const r = await corrigerFichesPays(db);
    expect(
      r.filter((x) => x.etat !== 'à jour').map((x) => `${x.pays}.${x.colonne} ${x.etat}`).sort(),
    ).toEqual([
      'are.mvpNoteEn réécrit',
      'are.mvpNoteFr réécrit',
      'can.mvpNoteEn réécrit',
      'can.mvpNoteFr réécrit',
    ]);
    expect(table.get('can')!.mvpNoteFr).toMatch(/^Tu résides en RD Congo, au Soudan du Sud ou en Ouganda \?/);
  });

  it('garde une retouche faite dans l’admin et le dit', async () => {
    const lignes = anciennesLignes();
    const gbr = lignes.find((l) => l.id === 'gbr')!;
    gbr.visaOverviewFr = 'Texte écrit par un conseiller.';
    gbr.whyStudyBulletsFr = ['Une seule puce, écrite par un conseiller.'];
    gbr.lastVerifiedAt = new Date('2026-12-20T00:00:00.000Z');
    const { db, table } = base(lignes);
    const r = await corrigerFichesPays(db);
    expect(
      r.filter((x) => x.etat !== 'réécrit').map((x) => `${x.pays}.${x.colonne}`),
    ).toEqual([
      'gbr.whyStudyBulletsFr',
      'gbr.visaOverviewFr',
      'gbr.lastVerifiedAt',
    ]);
    expect(r.filter((x) => x.etat === 'gardé')).toHaveLength(3);
    expect(table.get('gbr')!.visaOverviewFr).toBe(
      'Texte écrit par un conseiller.',
    );
  });

  it('quiz : garde le texte retouché et corrige les autres du même pays', async () => {
    const quiz = anciensQuiz();
    const usa = quiz.find((q) => q.countryId === 'usa')! as {
      verdicts: Record<string, Ligne>;
    };
    usa.verdicts.eligible.titleFr = 'Titre écrit par un conseiller';
    const { db, tableQuiz } = base(anciennesLignes(), quiz);
    const r = await corrigerFichesPays(db);
    expect(
      r.filter((x) => x.etat !== 'réécrit').map((x) => `${x.pays}.${x.colonne} ${x.etat}`),
    ).toEqual(['usa.quiz.verdicts.eligible.titleFr gardé']);
    const { eligible } = (tableQuiz.get('usa') as typeof usa).verdicts;
    expect(eligible.titleFr).toBe('Titre écrit par un conseiller');
    expect(eligible.messageFr).toMatch(/visas étudiants sont suspendus/);
  });

  it('quiz : modifié entre la lecture et l’écriture, il n’est pas écrasé', async () => {
    const { db, tableQuiz } = base(anciennesLignes());
    const lire = db.countryEligibilityQuiz.findUnique;
    db.countryEligibilityQuiz.findUnique = async (args) => {
      const lu = await lire(args);
      if (args.where.countryId === 'fra') {
        (tableQuiz.get('fra')!.questions as Ligne[])[0].textFr = 'Autre texte';
      }
      return lu;
    };
    const r = await corrigerFichesPays(db);
    const fra = r.filter((x) => x.pays === 'fra' && x.colonne.startsWith('quiz.'));
    expect(fra.length).toBeGreaterThan(0);
    expect(fra.every((x) => x.etat === 'gardé')).toBe(true);
    expect((tableQuiz.get('fra')!.questions as Ligne[])[0].textFr).toBe('Autre texte');
  });

  it('signale un pays absent sans rien créer', async () => {
    const { db, table } = base(
      anciennesLignes().filter((l) => l.id !== 'senegal'),
    );
    const r = await corrigerFichesPays(db);
    expect(new Set(r.filter((x) => x.etat === 'absent').map((x) => x.pays))).toEqual(
      new Set(['senegal']),
    );
    expect(table.has('senegal')).toBe(false);
  });
});

describe('textes des fiches pays', () => {
  it('les étapes se découpent dans l’app : « · », sans flèche ni numéro', () => {
    for (const c of FICHES) {
      for (const l of LANGUES) {
        const etapes = texte(c[`howItWorks${l}`])
          .split('·')
          .map((s) => s.trim());
        expect(etapes.length).toBeGreaterThanOrEqual(4);
        for (const e of etapes) {
          expect(e).not.toBe('');
          expect(e).not.toMatch(/→|^\d+[.)]/);
        }
      }
      expect(texte(c.howItWorksFr).split('·')).toHaveLength(
        texte(c.howItWorksEn).split('·').length,
      );
    }
  });

  it('chaque fiche a une date de vérification et une source officielle', () => {
    for (const c of FICHES) {
      expect(new Date(c.lastVerifiedAt as string).toISOString()).toBe(
        '2026-12-24T00:00:00.000Z',
      );
      expect(c.sourceUrl).toMatch(/^https:\/\//);
    }
  });

  it('les faits périmés ont disparu, dans les deux langues', () => {
    const tout = FICHES.map((c) =>
      Object.entries(c)
        .map(([k, v]) => (k === 'quiz' ? JSON.stringify(v) : texte(v)))
        .join('\n'),
    ).join('\n');
    // France : 7 380 €/an remplacé par le seuil du 01/12/2026.
    expect(tout).not.toMatch(/7[ ,]380/);
    // Royaume-Uni : deux ans de visa Graduate, c'est fini au 01/01/2027.
    expect(tout).not.toMatch(/Graduate Route|2-year Graduate/);
    // Rentrées passées ou intenables.
    expect(tout).not.toMatch(/(Septembre|September) 2026|(Janvier|January) 2027(?! \()/i);
    // Notes internes servies par erreur au public.
    expect(tout).not.toMatch(/au lancement|at launch|Fiche propre|Dedicated UK profile/);
  });

  it('Espagne : le visa Schengen n’est cité que pour dire qu’il ne convient pas', () => {
    const esp = FICHES.find((c) => c.id === 'esp')!;
    expect(texte(esp.visaOverviewFr)).toContain('et non un visa Schengen');
    expect(texte(esp.visaOverviewEn)).toContain('not a Schengen visa');
    expect(texte(esp.howItWorksFr)).not.toContain('Schengen');
    expect(texte(esp.howItWorksEn)).not.toContain('Schengen');
  });

  it('quiz : bonnes prépositions, et jamais « éligible » pour les États-Unis', () => {
    const messages = Object.fromEntries(
      M5_COUNTRY_SEEDS.map((c) => [c.id, c.quiz.verdicts.eligible]),
    );
    expect(messages.fra.messageFr).toContain('étudier en France');
    expect(messages.can.messageFr).toContain('étudier au Canada');
    expect(messages.mar.messageFr).toContain('étudier au Maroc');
    expect(messages.gbr.messageFr).toContain('étudier au Royaume-Uni');
    expect(messages.gbr.messageEn).toContain('study in the UK');
    expect(messages.are.messageFr).toContain('étudier aux Émirats');
    expect(messages.usa.titleFr).not.toMatch(/éligible/i);
    expect(messages.usa.titleEn).not.toMatch(/eligible/i);
    expect(messages.usa.messageFr).toMatch(/visas étudiants sont suspendus/);
    expect(messages.usa.messageEn).toMatch(/visas are suspended/);
  });

  it('Royaume-Uni : la suspension des visas étudiants est annoncée en tête', () => {
    const gbr = FICHES.find((c) => c.id === 'gbr')!;
    expect(texte(gbr.mvpNoteFr)).toMatch(/camerounaise.*26 mars 2026/);
    expect(texte(gbr.mvpNoteEn)).toMatch(/Cameroonian.*26 March 2026/);
    expect(texte(gbr.whyStudyBulletsFr)).toContain('18 mois');
    expect(texte(gbr.whyStudyBulletsEn)).toContain('18 months');
  });

  it('Canada et Émirats : la note nomme chaque pays que le quiz refuse, et lui seul', () => {
    const court: Record<string, [string, string]> = { CD: ['RD Congo', 'DR Congo'] };
    const refus = new Map(
      studentVisaRestrictionsConfig().map((r) => [
        r.destinationId,
        r.countries.map((c) => court[c.code] ?? [c.nameFr, c.nameEn]),
      ]),
    );
    const cites = [...refus.get('can')!];
    for (const id of ['can', 'are']) {
      const fiche = FICHES.find((c) => c.id === id)!;
      const attendus = refus.get(id)!;
      expect(attendus.length).toBeGreaterThan(1);
      for (const [fr, en] of cites) {
        const refuse = attendus.some(([x]) => x === fr);
        expect([id, fr, texte(fiche.mvpNoteFr).includes(fr)]).toEqual([id, fr, refuse]);
        expect([id, en, texte(fiche.mvpNoteEn).includes(en)]).toEqual([id, en, refuse]);
      }
    }
  });

  it('Sénégal : le Mali, le Burkina Faso et le Niger ne sont plus dans la CEDEAO', () => {
    expect(SENEGAL_COUNTRY.visaOverviewFr).toMatch(
      /CEDEAO.*jusqu'à nouvel ordre.*Mali, du Burkina Faso et du Niger/,
    );
    expect(SENEGAL_COUNTRY.visaOverviewEn).toMatch(
      /ECOWAS.*until further notice.*Mali, Burkina Faso and Niger/,
    );
  });
});
