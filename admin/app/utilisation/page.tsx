'use client';

import { CSSProperties, useEffect, useState } from 'react';

import { useAdminAuth } from '../../components/admin-auth-provider';
import { DashboardShell } from '../../components/dashboard-shell';
import { useLocale } from '../../components/locale-provider';
import { Alert, EmptyState, Skeleton } from '../../components/ui';
import { apiFetch } from '../../lib/api-client';
import {
  type AppBuildAdoption,
  type AppUsage,
  countryRows,
  featureRows,
  type UsageRow,
  versionRows,
} from '../../lib/app-usage';

const cardStyle: CSSProperties = {
  background: 'var(--surface)',
  border: '1px solid var(--border)',
  borderRadius: 16,
  padding: 16,
};

const titleStyle: CSSProperties = {
  margin: 0,
  fontSize: 'var(--text-base)',
  fontWeight: 800,
  color: 'var(--ink)',
};

const noteStyle: CSSProperties = {
  margin: '4px 0 0',
  fontSize: 'var(--text-xs)',
  color: 'var(--text-muted)',
};

function Stat({
  label,
  value,
  note,
}: Readonly<{ label: string; value: string; note?: string }>) {
  return (
    <div style={cardStyle}>
      <p style={{ ...noteStyle, margin: 0, fontWeight: 700 }}>{label}</p>
      <p
        style={{
          margin: '6px 0 0',
          fontSize: 28,
          fontWeight: 800,
          letterSpacing: '-0.5px',
          color: 'var(--ink)',
          fontFamily: 'var(--font-jakarta, inherit)',
        }}
      >
        {value}
      </p>
      {note ? <p style={noteStyle}>{note}</p> : null}
    </div>
  );
}

/** Une répartition : libellé, barre, nombre et part. */
function Breakdown({
  title,
  note,
  rows,
  empty,
  format,
}: Readonly<{
  title: string;
  note: string;
  rows: UsageRow[];
  empty: string;
  format: (value: number) => string;
}>) {
  return (
    <section style={cardStyle} aria-label={title}>
      <h3 style={titleStyle}>{title}</h3>
      <p style={noteStyle}>{note}</p>
      {rows.length === 0 ? (
        <EmptyState title={empty} />
      ) : (
        <ul
          style={{
            listStyle: 'none',
            margin: '14px 0 0',
            padding: 0,
            display: 'grid',
            gap: 12,
          }}
        >
          {rows.map((row) => (
            <li key={row.label}>
              <div
                style={{
                  display: 'flex',
                  justifyContent: 'space-between',
                  gap: 12,
                  fontSize: 'var(--text-sm)',
                  color: 'var(--ink)',
                }}
              >
                <span>{row.label}</span>
                <span style={{ whiteSpace: 'nowrap' }}>
                  <strong>{format(row.count)}</strong>{' '}
                  <span style={{ color: 'var(--text-muted)' }}>
                    ({Math.round(row.share * 100)} %)
                  </span>
                </span>
              </div>
              <div
                aria-hidden="true"
                style={{
                  marginTop: 5,
                  height: 6,
                  borderRadius: 3,
                  background: 'var(--border-soft)',
                }}
              >
                <div
                  style={{
                    width: `${Math.min(100, row.share * 100)}%`,
                    height: '100%',
                    borderRadius: 3,
                    background: '#2563eb',
                  }}
                />
              </div>
            </li>
          ))}
        </ul>
      )}
    </section>
  );
}

export default function UsagePage() {
  const { session } = useAdminAuth();
  const { t, locale } = useLocale();
  const [usage, setUsage] = useState<AppUsage | null>(null);
  const [builds, setBuilds] = useState<AppBuildAdoption | null>(null);
  const [failed, setFailed] = useState(false);

  useEffect(() => {
    if (!session) return;
    void Promise.all([
      apiFetch<AppUsage>('/admin/usage'),
      apiFetch<AppBuildAdoption>('/admin/app-builds'),
    ])
      .then(([usageResponse, buildsResponse]) => {
        setUsage(usageResponse);
        setBuilds(buildsResponse);
        setFailed(false);
      })
      .catch(() => setFailed(true));
  }, [session]);

  const format = (value: number) =>
    new Intl.NumberFormat(locale === 'en' ? 'en-GB' : 'fr-FR').format(value);
  const grid = (min: number): CSSProperties => ({
    display: 'grid',
    gap: 14,
    gridTemplateColumns: `repeat(auto-fit, minmax(min(${min}px, 100%), 1fr))`,
  });

  return (
    <DashboardShell title={t('usage.title')} subtitle={t('usage.subtitle')}>
      <div style={{ display: 'grid', gap: 14 }}>
        {failed ? <Alert variant="danger">{t('usage.loadError')}</Alert> : null}
        {!failed && (!usage || !builds) ? <Skeleton height={160} /> : null}
        {usage && builds ? (
          <>
            <div style={grid(170)}>
              <Stat label={t('usage.day')} value={format(usage.active.day)} />
              <Stat
                label={t('usage.week')}
                value={format(usage.active.week)}
                note={`${format(usage.newProfiles.week)} ${t('usage.newAccounts')}`}
              />
              <Stat
                label={t('usage.month')}
                value={format(usage.active.month)}
                note={`${format(usage.newProfiles.month)} ${t('usage.newAccounts')}`}
              />
              <Stat
                label={t('usage.all')}
                value={format(usage.allProfiles)}
                note={`${format(builds.neverSeen.count)} ${t('usage.neverSeen')}`}
              />
            </div>
            <div style={grid(320)}>
              <Breakdown
                title={t('usage.featuresTitle')}
                note={t('usage.featuresNote')}
                rows={featureRows(usage, (key) => t(`usage.feature_${key}`))}
                empty={t('usage.empty')}
                format={format}
              />
              <Breakdown
                title={t('usage.countriesTitle')}
                note={t('usage.monthNote')}
                rows={countryRows(usage, {
                  unknown: t('usage.unknownCountry'),
                  others: t('usage.otherCountries'),
                })}
                empty={t('usage.empty')}
                format={format}
              />
              <Breakdown
                title={t('usage.versionsTitle')}
                note={t('usage.monthNote')}
                rows={versionRows(builds, t('usage.unknownVersion'))}
                empty={t('usage.empty')}
                format={format}
              />
            </div>
            <p style={noteStyle}>{t('usage.footnote')}</p>
          </>
        ) : null}
      </div>
    </DashboardShell>
  );
}
