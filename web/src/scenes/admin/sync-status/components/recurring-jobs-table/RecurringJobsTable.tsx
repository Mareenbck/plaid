import type { JobRun, RecurringJob } from '@graphql/sync-status/syncStatus.types';

import { formatDateTime, formatDuration, STATUS_LABELS } from '../../syncStatus.format';
import styles from './RecurringJobsTable.module.css';

type RecurringJobsTableProps = {
  jobs: RecurringJob[];
  // Days a finished run stays visible (Solid Queue's configuration).
  historyDays: number;
};

export function RecurringJobsTable({ jobs, historyDays }: RecurringJobsTableProps) {
  if (jobs.length === 0) {
    return (
      <p className={styles.empty}>
        Aucun job récurrent : ils sont déclarés dans config/recurring.yml et enregistrés au démarrage de Solid Queue.
      </p>
    );
  }

  return (
    <div className={styles.scroller}>
      <table className={styles.table}>
        <caption className={styles.caption}>Jobs récurrents</caption>
        <thead>
          <tr>
            <th scope="col">Job</th>
            <th scope="col">Statut</th>
            <th scope="col">Dernier passage</th>
            <th scope="col">Durée</th>
            <th scope="col">Prochain passage</th>
          </tr>
        </thead>
        <tbody>
          {jobs.map((job) => (
            <JobRow
              key={job.key}
              job={job}
              historyDays={historyDays}
            />
          ))}
        </tbody>
      </table>
    </div>
  );
}

function JobRow({
  job: { name, schedule, nextRunAt, lastRun, late },
  historyDays,
}: {
  job: RecurringJob;
  historyDays: number;
}) {
  return (
    <tr>
      <th scope="row">
        <span className={styles.name}>{name}</span>
        <span className={styles.schedule}>{schedule}</span>
      </th>
      <td>
        {late && <span className={`${styles.status} ${styles.late}`}>En retard</span>}
        <RunStatus
          run={lastRun}
          historyDays={historyDays}
          previous={late}
        />
      </td>
      <td>{lastRun?.startedAt ? formatDateTime(lastRun.startedAt) : '—'}</td>
      <td>{lastRun?.durationSeconds != null ? formatDuration(lastRun.durationSeconds) : '—'}</td>
      <td>{nextRunAt ? formatDateTime(nextRunAt) : '—'}</td>
    </tr>
  );
}

// Finished runs are kept `historyDays` days: without one, the job has not run since.
// For a late job, the last run is a previous one: it is said so, as a detail.
function RunStatus({ run, historyDays, previous }: { run: JobRun | null; historyDays: number; previous: boolean }) {
  if (!run) {
    return <span className={styles.noRun}>Aucun passage depuis {historyDays} jours</span>;
  }

  if (previous) {
    return (
      <span className={styles.previousRun}>
        Passage précédent : {STATUS_LABELS[run.status]}
        {run.error && <span className={styles.error}>{run.error}</span>}
      </span>
    );
  }

  return (
    <>
      <span className={`${styles.status} ${styles[run.status.toLowerCase()]}`}>{STATUS_LABELS[run.status]}</span>
      {run.error && <span className={styles.error}>{run.error}</span>}
    </>
  );
}
