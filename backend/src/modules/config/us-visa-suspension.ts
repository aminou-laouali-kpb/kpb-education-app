// ─────────────────────────────────────────────────────────────────────────────
// Suspension des visas étudiants américains (F, M, J) : l'ANCIENNE clé
// `usVisaSuspension` de `/config/app`.
//
// Décision du propriétaire du 17/10/2026 : on garde les États-Unis pour tout le
// monde, mais les fiches établissement, formation et pays des États-Unis portent
// un avis sobre — « Les demandes de visa étudiant sont actuellement suspendues
// pour les ressortissants de : … ».
//
// La liste, ses sources et ses variables vivent dans
// `student-visa-restrictions.ts`, avec celles des autres destinations. Ce fichier
// n'en garde que la FORME que lisent les builds jusqu'à la 59 et le bot de la
// communauté : les deux clés servies ne peuvent pas diverger.
// ─────────────────────────────────────────────────────────────────────────────
import {
  studentVisaRestrictionConfig,
  type VisaRestrictedCountry,
  type VisaRestrictionEnv,
} from './student-visa-restrictions';

export type UsVisaSuspension = {
  /** Vide = aucune suspension : l'app ne montre aucun avis. */
  countries: VisaRestrictedCountry[];
  /** Les catégories de visa concernées, pour le texte de l'avis. */
  visaTypes: string[];
  /** Jour nu `AAAA-MM-JJ`, ou `null` quand la liste personnalisée n'en donne pas. */
  lastVerifiedAt: string | null;
  sourceUrl: string;
};

export function usVisaSuspensionConfig(env: VisaRestrictionEnv): UsVisaSuspension {
  const { countries, lastVerifiedAt, sourceUrl } = studentVisaRestrictionConfig('usa', env);
  return { countries, visaTypes: ['F', 'M', 'J'], lastVerifiedAt, sourceUrl };
}
