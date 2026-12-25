/**
 * Corrige en base les textes des 11 fiches pays et de leur quiz d'éligibilité
 * (relevé du 24/12/2026). Règle :
 * src/modules/countries/country-copy-fix.ts.
 *
 *   npm run fix:country-copy                # simulation, n'écrit rien
 *   npm run fix:country-copy -- --apply     # écrit
 */
import { existsSync } from 'node:fs';
import { loadEnvFile } from 'node:process';

import { PrismaClient } from '@prisma/client';

import {
  corrigerFichesPays,
  type ClientPays,
  type ResultatDeFiche,
} from '../src/modules/countries/country-copy-fix';

if (existsSync('.env')) loadEnvFile?.('.env');

const prisma = new PrismaClient();
const ANNULE = Symbol('simulation');

/// Plus de 200 champs, un UPDATE chacun : le délai par défaut (5 s) serait trop court
/// sur un serveur chargé, et une transaction coupée ne corrigerait rien.
const DELAIS = { maxWait: 10_000, timeout: 60_000 };

async function main() {
  const apply = process.argv.includes('--apply');
  let detail: ResultatDeFiche[] = [];
  if (apply) {
    detail = await prisma.$transaction(
      (tx) => corrigerFichesPays(tx as unknown as ClientPays),
      DELAIS,
    );
  } else {
    try {
      await prisma.$transaction(async (tx) => {
        detail = await corrigerFichesPays(tx as unknown as ClientPays);
        throw ANNULE;
      }, DELAIS);
    } catch (e) {
      if (e !== ANNULE) throw e;
    }
  }

  const compte = (etat: string, liste = detail) =>
    liste.filter((d) => d.etat === etat).length;
  for (const pays of new Set(detail.map((d) => d.pays))) {
    const liste = detail.filter((d) => d.pays === pays);
    console.log(
      `${pays.padEnd(8)} réécrits ${compte('réécrit', liste)} · à jour ${compte('à jour', liste)} · gardés ${compte('gardé', liste)} · absents ${compte('absent', liste)}`,
    );
  }
  for (const d of detail.filter((x) => x.etat === 'gardé')) {
    console.log(`gardé : ${d.pays}.${d.colonne} (texte retouché dans l’admin)`);
  }
  const total = compte('réécrit');
  console.log(
    apply
      ? `\n${total} champ(s) réécrit(s) sur ${detail.length}.`
      : `\nSimulation — ${total} champ(s) sur ${detail.length} seraient réécrits. Transaction annulée.${total ? ' Relancer avec --apply.' : ''}`,
  );
}

main()
  .catch((e) => {
    console.error(e);
    process.exitCode = 1;
  })
  .finally(() => prisma.$disconnect());
