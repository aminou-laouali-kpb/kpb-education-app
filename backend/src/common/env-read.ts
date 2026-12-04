/**
 * Lecture des réglages d'environnement AU MOMENT DE L'APPEL (pas à la
 * construction du service) : un drapeau changé puis un redémarrage suffisent,
 * et les tests posent la variable sans reconstruire le service.
 */

/** `true` seulement si la variable vaut exactement « true » (casse libre). */
export function envFlag(name: string): boolean {
  return (process.env[name] ?? '').trim().toLowerCase() === 'true';
}

/** Entier borné à [min, max] ; absent ou illisible → `fallback`. */
export function envInt(
  name: string,
  fallback: number,
  min: number,
  max: number,
): number {
  const parsed = Number.parseInt((process.env[name] ?? '').trim(), 10);
  if (!Number.isFinite(parsed)) return fallback;
  return Math.min(max, Math.max(min, parsed));
}
