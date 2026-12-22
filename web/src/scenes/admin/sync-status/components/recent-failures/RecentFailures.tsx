import type { JobFailure } from '@graphql/sync-status/syncStatus.types';

import { formatDateTime } from '../../syncStatus.format';
import styles from './RecentFailures.module.css';

type RecentFailuresProps = {
  failures: JobFailure[];
};

// Failures stay in Solid Queue until the job is retried or discarded: they are listed even when the job ran fine since.
export function RecentFailures({ failures }: RecentFailuresProps) {
  return (
    <section
      className={styles.section}
      aria-labelledby="recent-failures-heading"
    >
      <h2
        id="recent-failures-heading"
        className={styles.heading}
      >
        Échecs récents
      </h2>
      {failures.length === 0 ? (
        <p className={styles.none}>Aucun échec.</p>
      ) : (
        <ul className={styles.list}>
          {failures.map(({ jobClass, failedAt, error }) => (
            <li
              key={`${jobClass}-${failedAt}`}
              className={styles.failure}
            >
              <p className={styles.meta}>
                <span className={styles.job}>{jobClass}</span> ·{' '}
                <time dateTime={failedAt}>{formatDateTime(failedAt)}</time>
              </p>
              <p className={styles.error}>{error}</p>
            </li>
          ))}
        </ul>
      )}
    </section>
  );
}
