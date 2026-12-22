import type { RatingSource } from '@graphql/generated';
import type { CatalogVolumes as Volumes, SyncStatus } from '@graphql/sync-status/syncStatus.types';

import styles from './CatalogVolumes.module.css';

const RATING_NAMES: Record<RatingSource, string> = {
  IMDB: 'IMDb',
  ROTTEN_TOMATOES: 'Rotten Tomatoes',
  METACRITIC: 'Metacritic',
  TMDB: 'TMDB',
};

const NUMBER = new Intl.NumberFormat('fr-FR');

type CatalogVolumesProps = {
  catalog: Volumes;
  omdbQuota: SyncStatus['omdbQuota'];
};

export function CatalogVolumes({ catalog: { movies, series, platforms, ratings }, omdbQuota }: CatalogVolumesProps) {
  const figures = [
    { label: 'Quota OMDb', value: `${NUMBER.format(omdbQuota.used)} / ${NUMBER.format(omdbQuota.limit)} aujourd'hui` },
    { label: 'Films', value: NUMBER.format(movies) },
    { label: 'Séries', value: NUMBER.format(series) },
    { label: 'Plateformes', value: NUMBER.format(platforms) },
    ...ratings.map(({ source, count }) => ({
      label: `Notes ${RATING_NAMES[source]}`,
      value: NUMBER.format(count),
    })),
  ];

  return (
    <section
      className={styles.section}
      aria-labelledby="catalog-volumes-heading"
    >
      <h2
        id="catalog-volumes-heading"
        className={styles.heading}
      >
        Quota et catalogue
      </h2>
      <dl className={styles.figures}>
        {figures.map(({ label, value }) => (
          <div
            key={label}
            className={styles.figure}
          >
            <dt className={styles.label}>{label}</dt>
            <dd className={styles.value}>{value}</dd>
          </div>
        ))}
      </dl>
    </section>
  );
}
