// Fiches pays : remplace en base les textes faux, périmés ou illisibles relevés
// le 24/12/2026 (visa Graduate britannique, visa espagnol, ressources à prouver
// pour la France, rentrées passées, étapes affichées d'un seul bloc…).
//
// Le nouveau texte est lu dans les seeds (m5-countries.seed.ts, senegal.seed.ts),
// l'ancien dans les relevés de production (24/12/2026, puis 26/12/2026 pour les
// notes du Canada et des Émirats, corrigées deux fois). On ne réécrit QUE les
// champs qui portent encore l'ancien texte mot pour mot : une retouche faite
// dans l'admin reste intacte, et la condition est portée par l'UPDATE lui-même.
// Rejouable : 0 la seconde fois.
//
// `seed:countries-m5` ne peut pas faire ce travail : il ne crée que les pays
// manquants et ne réécrit jamais une ligne existante.

import {
  QUIZ_SERVIS_2026_12_24,
  TEXTES_SERVIS_2026_12_24,
} from './data/country-copy.served-2026-12-24';
import { TEXTES_SERVIS_2026_12_26 } from './data/country-copy.served-2026-12-26';
import { M5_COUNTRY_SEEDS } from './data/m5-countries.seed';
import { SENEGAL_COUNTRY } from './data/senegal.seed';

export type ValeurDeFiche = string | string[] | Date | null;

export interface CorrectionDeFiche {
  pays: string;
  colonne: string;
  ancien: ValeurDeFiche;
  nouveau: ValeurDeFiche;
}

/// `réécrit` : l'ancien texte était là, le nouveau l'a remplacé.
/// `à jour`  : le nouveau texte y est déjà.
/// `gardé`   : ni l'un ni l'autre, donc une retouche faite dans l'admin.
/// `absent`  : le pays n'existe pas dans cette base.
export type EtatDeChamp = 'réécrit' | 'à jour' | 'gardé' | 'absent';

export interface ResultatDeFiche extends CorrectionDeFiche {
  etat: EtatDeChamp;
}

/// Le strict nécessaire de Prisma, pour qu'un faux en mémoire suffise en test.
export interface ClientPays {
  country: {
    findUnique(args: {
      where: { id: string };
    }): Promise<Record<string, unknown> | null>;
    updateMany(args: {
      where: Record<string, unknown>;
      data: Record<string, unknown>;
    }): Promise<{ count: number }>;
  };
  countryEligibilityQuiz: {
    findUnique(args: {
      where: { countryId: string };
    }): Promise<Record<string, unknown> | null>;
    updateMany(args: {
      where: Record<string, unknown>;
      data: Record<string, unknown>;
    }): Promise<{ count: number }>;
  };
}

const COLONNES_DE_DATE = new Set(['lastVerifiedAt']);

function valeur(colonne: string, brut: unknown): ValeurDeFiche {
  if (brut === null || brut === undefined) return null;
  if (Array.isArray(brut)) return [...(brut as string[])];
  if (COLONNES_DE_DATE.has(colonne)) return new Date(brut as string | Date);
  return brut as string;
}

function memeValeur(a: ValeurDeFiche, b: unknown): boolean {
  if (a instanceof Date) {
    return b instanceof Date && a.getTime() === b.getTime();
  }
  if (Array.isArray(a)) {
    return (
      Array.isArray(b) && a.length === b.length && a.every((x, i) => x === b[i])
    );
  }
  return a === (b ?? null);
}

function nouveauxTextes(pays: string): Record<string, unknown> {
  if (pays === 'senegal') return SENEGAL_COUNTRY;
  const seed = M5_COUNTRY_SEEDS.find((c) => c.id === pays);
  if (!seed) throw new Error(`Pays « ${pays} » absent des seeds.`);
  return seed as unknown as Record<string, unknown>;
}

export const COUNTRY_COPY_FIXES: readonly CorrectionDeFiche[] = Object.entries(
  TEXTES_SERVIS_2026_12_24,
).flatMap(([pays, releve]) => {
  const textes = nouveauxTextes(pays);
  // Le dernier texte servi l'emporte : c'est lui qui est en base.
  const anciens = { ...releve, ...TEXTES_SERVIS_2026_12_26[pays] };
  return Object.entries(anciens).map(([colonne, ancien]) => ({
    pays,
    colonne,
    ancien: valeur(colonne, ancien),
    nouveau: valeur(colonne, textes[colonne]),
  }));
});

interface Quiz {
  questions: Record<string, unknown>[];
  verdicts: Record<string, Record<string, unknown>>;
}

/// L'objet qui porte le texte, et sa clé : « questions.q7_financial_proof.textFr ».
function porteur(
  quiz: Quiz,
  chemin: string,
): [Record<string, unknown>, string] | null {
  const [bloc, id, champ] = chemin.split('.');
  const objet =
    bloc === 'questions'
      ? quiz.questions.find((x) => x.id === id)
      : quiz.verdicts[id];
  return objet ? [objet, champ] : null;
}

/// Les textes du quiz d'éligibilité (montant à prouver pour la France, « étudier
/// en Canada », « Tu es éligible ! » alors que le visa américain est suspendu).
/// `colonne` y vaut « quiz. » suivi du chemin du texte.
export const COUNTRY_QUIZ_FIXES: readonly CorrectionDeFiche[] = Object.entries(
  QUIZ_SERVIS_2026_12_24,
).flatMap(([pays, anciens]) => {
  const quiz = nouveauxTextes(pays).quiz as Quiz;
  return Object.entries(anciens).map(([chemin, ancien]) => {
    const cible = porteur(quiz, chemin);
    if (!cible) throw new Error(`Quiz « ${pays} » : ${chemin} introuvable.`);
    return {
      pays,
      colonne: `quiz.${chemin}`,
      ancien,
      nouveau: cible[0][cible[1]] as string,
    };
  });
});

/// Le quiz tient dans deux colonnes JSON : on ne change que les textes encore à
/// l'ancienne version, et l'UPDATE exige que le JSON lu soit toujours en place.
async function corrigerQuiz(db: ClientPays): Promise<ResultatDeFiche[]> {
  const out: ResultatDeFiche[] = [];
  for (const pays of new Set(COUNTRY_QUIZ_FIXES.map((f) => f.pays))) {
    const fixes = COUNTRY_QUIZ_FIXES.filter((f) => f.pays === pays);
    const ligne = await db.countryEligibilityQuiz.findUnique({
      where: { countryId: pays },
    });
    if (!ligne) {
      out.push(...fixes.map((f) => ({ ...f, etat: 'absent' as const })));
      continue;
    }
    const { questions, verdicts } = ligne;
    const suite = structuredClone({ questions, verdicts }) as Quiz;
    const etats = fixes.map((f): ResultatDeFiche => {
      const cible = porteur(suite, f.colonne.slice('quiz.'.length));
      const actuel = cible?.[0][cible[1]];
      if (cible && actuel === f.ancien) {
        cible[0][cible[1]] = f.nouveau;
        return { ...f, etat: 'réécrit' };
      }
      return { ...f, etat: actuel === f.nouveau ? 'à jour' : 'gardé' };
    });
    if (etats.some((e) => e.etat === 'réécrit')) {
      const { count } = await db.countryEligibilityQuiz.updateMany({
        where: {
          countryId: pays,
          questions: { equals: questions },
          verdicts: { equals: verdicts },
        },
        data: { questions: suite.questions, verdicts: suite.verdicts },
      });
      if (count === 0) {
        for (const e of etats) if (e.etat === 'réécrit') e.etat = 'gardé';
      }
    }
    out.push(...etats);
  }
  return out;
}

/** Réécrit chaque champ encore à l'ancien texte ; renvoie l'état de chacun. */
export async function corrigerFichesPays(
  db: ClientPays,
): Promise<ResultatDeFiche[]> {
  const lignes = new Map<string, Record<string, unknown> | null>();
  const out: ResultatDeFiche[] = [];
  for (const f of COUNTRY_COPY_FIXES) {
    if (!lignes.has(f.pays)) {
      lignes.set(
        f.pays,
        await db.country.findUnique({ where: { id: f.pays } }),
      );
    }
    const ligne = lignes.get(f.pays);
    if (!ligne) {
      out.push({ ...f, etat: 'absent' });
      continue;
    }
    const { count } = await db.country.updateMany({
      where: {
        id: f.pays,
        [f.colonne]: Array.isArray(f.ancien) ? { equals: f.ancien } : f.ancien,
      },
      data: { [f.colonne]: f.nouveau },
    });
    out.push({
      ...f,
      etat:
        count > 0
          ? 'réécrit'
          : memeValeur(f.nouveau, ligne[f.colonne])
            ? 'à jour'
            : 'gardé',
    });
  }
  return [...out, ...(await corrigerQuiz(db))];
}
