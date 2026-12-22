import type { JobRunStatus } from '@graphql/generated';

// Dates are shown in Paris time, wherever the page is opened: the jobs are scheduled in Paris time.
const DATE_TIME = new Intl.DateTimeFormat('fr-FR', {
  dateStyle: 'short',
  timeStyle: 'short',
  timeZone: 'Europe/Paris',
});

export const STATUS_LABELS: Record<JobRunStatus, string> = {
  SUCCEEDED: 'OK',
  FAILED: 'En erreur',
  RUNNING: 'En cours',
  WAITING: 'En attente',
};

// "22/12/2026 04:00".
export function formatDateTime(isoDate: string): string {
  return DATE_TIME.format(new Date(isoDate));
}

// "45 s", "12 min", "3 min 20 s", "1 h 05 min".
export function formatDuration(seconds: number): string {
  if (seconds < 60) {
    return `${seconds} s`;
  }
  if (seconds < 3600) {
    const remainder = seconds % 60;
    return remainder ? `${Math.floor(seconds / 60)} min ${remainder} s` : `${seconds / 60} min`;
  }
  const minutes = Math.floor((seconds % 3600) / 60);
  return `${Math.floor(seconds / 3600)} h ${String(minutes).padStart(2, '0')} min`;
}
