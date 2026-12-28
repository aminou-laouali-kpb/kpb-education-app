/** Réponses de `GET /admin/usage` et `GET /admin/app-builds` : des comptages. */
export type UsageFeature =
  | 'followedScholarship'
  | 'savedOther'
  | 'case'
  | 'aiChat'
  | 'orientation';

export interface AppUsage {
  allProfiles: number;
  active: { day: number; week: number; month: number };
  newProfiles: { week: number; month: number };
  byCountry: { country: string | null; count: number }[];
  otherCountries: number;
  features: { feature: UsageFeature; count: number }[];
}

export interface AppBuildAdoption {
  activeProfiles: number;
  byVersion: { version: string; count: number; share: number }[];
  unknownVersion: { count: number; share: number };
  neverSeen: { count: number; share: number };
}

export interface UsageRow {
  label: string;
  count: number;
  /** Part des comptes actifs du mois, de 0 à 1. */
  share: number;
}

const share = (count: number, whole: number) => (whole > 0 ? count / whole : 0);

export function featureRows(
  usage: AppUsage,
  label: (feature: UsageFeature) => string,
): UsageRow[] {
  return usage.features.map(({ feature, count }) => ({
    label: label(feature),
    count,
    share: share(count, usage.active.month),
  }));
}

export function countryRows(
  usage: AppUsage,
  labels: { unknown: string; others: string },
): UsageRow[] {
  const rows = usage.byCountry.map(({ country, count }) => ({
    label: country ?? labels.unknown,
    count,
    share: share(count, usage.active.month),
  }));
  if (usage.otherCountries > 0) {
    rows.push({
      label: labels.others,
      count: usage.otherCountries,
      share: share(usage.otherCountries, usage.active.month),
    });
  }
  return rows;
}

export function versionRows(
  builds: AppBuildAdoption,
  unknown: string,
): UsageRow[] {
  const rows = builds.byVersion.map(({ version, count }) => ({
    label: version,
    count,
    share: share(count, builds.activeProfiles),
  }));
  if (builds.unknownVersion.count > 0) {
    rows.push({
      label: unknown,
      count: builds.unknownVersion.count,
      share: share(builds.unknownVersion.count, builds.activeProfiles),
    });
  }
  return rows;
}
