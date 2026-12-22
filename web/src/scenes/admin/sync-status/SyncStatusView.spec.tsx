import { screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';

import type { MockLink } from '@apollo/client/testing';

import {
  buildJobFailure,
  buildJobRun,
  buildRecurringJob,
  buildSyncStatus,
  syncStatusForbiddenMock,
  syncStatusMock,
  syncStatusNetworkErrorMock,
  syncStatusTooManyAttemptsMock,
} from '@graphql/sync-status/syncStatus.mocks';

import { renderWithProviders } from '../../../testUtils';
import { SyncStatusView } from './SyncStatusView';

const STORAGE_KEY = 'plaid.adminPassword';

function renderSyncStatus(mocks: MockLink.MockedResponse[] = []) {
  return renderWithProviders(<SyncStatusView />, { mocks, route: '/admin/synchros' });
}

async function signIn(password = 'test-admin-password') {
  const user = userEvent.setup();
  await user.type(screen.getByLabelText("Mot de passe d'administration"), password);
  await user.click(screen.getByRole('button', { name: "Afficher l'état" }));
  return user;
}

function jobsTable() {
  return screen.findByRole('table', { name: 'Jobs récurrents' });
}

// Cells of the row whose header is `jobName`, as the user reads them.
async function jobRow(jobName: string) {
  const row = within(await jobsTable())
    .getByRole('rowheader', { name: new RegExp(jobName) })
    .closest('tr');
  if (!row) throw new Error(`No row for ${jobName}`);
  return within(row)
    .getAllByRole('cell')
    .map((cell) => cell.textContent);
}

describe('SyncStatusView', () => {
  beforeEach(() => sessionStorage.clear());

  describe('password', () => {
    it('asks for the admin password and shows nothing before', () => {
      renderSyncStatus();

      expect(screen.getByLabelText("Mot de passe d'administration")).toHaveAttribute('type', 'password');
      expect(screen.getByRole('button', { name: "Afficher l'état" })).toBeDisabled();
      expect(screen.queryByRole('table')).not.toBeInTheDocument();
    });

    it('says the password is wrong, and shows no data', async () => {
      renderSyncStatus([syncStatusForbiddenMock()]);

      await signIn('wrong');

      expect(await screen.findByRole('alert')).toHaveTextContent('Mot de passe incorrect');
      expect(screen.getByLabelText("Mot de passe d'administration")).toHaveAttribute('aria-invalid', 'true');
      expect(screen.queryByRole('table')).not.toBeInTheDocument();
      expect(sessionStorage.getItem(STORAGE_KEY)).toBeNull();
    });

    it('lets the user try again after a wrong password', async () => {
      renderSyncStatus([syncStatusForbiddenMock(), syncStatusMock()]);

      await signIn('wrong');
      await screen.findByText('Mot de passe incorrect');
      await signIn('test-admin-password');

      expect(await jobsTable()).toBeInTheDocument();
      expect(screen.queryByText('Mot de passe incorrect')).not.toBeInTheDocument();
    });

    it('keeps the password for the browser session', async () => {
      renderSyncStatus([syncStatusMock()]);

      await signIn('test-admin-password');
      await jobsTable();

      expect(sessionStorage.getItem(STORAGE_KEY)).toBe('test-admin-password');
    });

    it('does not ask again during the session', async () => {
      sessionStorage.setItem(STORAGE_KEY, 'test-admin-password');

      renderSyncStatus([syncStatusMock()]);

      expect(await jobsTable()).toBeInTheDocument();
      expect(screen.queryByLabelText("Mot de passe d'administration")).not.toBeInTheDocument();
    });

    it('says to wait after too many tries, and shows no data', async () => {
      renderSyncStatus([syncStatusTooManyAttemptsMock()]);

      await signIn('guess');

      expect(await screen.findByRole('alert')).toHaveTextContent(
        "Trop d'essais. Attendez une minute avant de réessayer.",
      );
      expect(screen.queryByRole('table')).not.toBeInTheDocument();
      expect(sessionStorage.getItem(STORAGE_KEY)).toBeNull();
    });

    it('asks again when the kept password is no longer right', async () => {
      sessionStorage.setItem(STORAGE_KEY, 'old');

      renderSyncStatus([syncStatusForbiddenMock()]);

      expect(await screen.findByText('Mot de passe incorrect')).toBeInTheDocument();
      expect(sessionStorage.getItem(STORAGE_KEY)).toBeNull();
    });
  });

  describe('recurring jobs', () => {
    it('shows the date, duration and OK status of the last run, and the next run', async () => {
      renderSyncStatus([syncStatusMock()]);
      await signIn();

      expect(await jobRow('Synchro du catalogue TMDB')).toEqual([
        'OK',
        '22/12/2026 04:00',
        '12 min',
        '23/12/2026 04:00',
      ]);
      expect(screen.getByText('every day at 4am Europe/Paris')).toBeInTheDocument();
    });

    it('shows a failed run with its error', async () => {
      const job = buildRecurringJob({
        key: 'enrich_omdb',
        name: 'Notes OMDb',
        lastRun: buildJobRun({
          status: 'FAILED',
          startedAt: '2026-12-22T05:00:00+01:00',
          finishedAt: '2026-12-22T05:00:30+01:00',
          durationSeconds: 30,
          error: 'OmdbClient::AuthenticationError: OMDb rejected the key',
        }),
      });
      renderSyncStatus([syncStatusMock(buildSyncStatus({ recurringJobs: [job] }))]);
      await signIn();

      expect(await jobRow('Notes OMDb')).toEqual([
        'En erreurOmdbClient::AuthenticationError: OMDb rejected the key',
        '22/12/2026 05:00',
        '30 s',
        '23/12/2026 04:00',
      ]);
    });

    it('shows a run in progress', async () => {
      const job = buildRecurringJob({
        key: 'sync_tmdb',
        name: 'Synchro du catalogue TMDB',
        lastRun: buildJobRun({ status: 'RUNNING', finishedAt: null, durationSeconds: null }),
      });
      renderSyncStatus([syncStatusMock(buildSyncStatus({ recurringJobs: [job] }))]);
      await signIn();

      expect((await jobRow('Synchro du catalogue TMDB')).slice(0, 3)).toEqual(['En cours', '22/12/2026 04:00', '—']);
    });

    it('says when a job has not run within the kept history', async () => {
      const job = buildRecurringJob({ key: 'database_backup', name: 'Sauvegarde de la base', lastRun: null });
      renderSyncStatus([syncStatusMock(buildSyncStatus({ recurringJobs: [job], historyDays: 3 }))]);
      await signIn();

      expect((await jobRow('Sauvegarde de la base')).slice(0, 3)).toEqual(['Aucun passage depuis 3 jours', '—', '—']);
    });

    it('shows a late job as late, not OK, with its previous run as a detail', async () => {
      const job = buildRecurringJob({
        key: 'sync_tmdb',
        name: 'Synchro du catalogue TMDB',
        late: true,
        lastRun: buildJobRun({ startedAt: '2026-12-21T04:00:00+01:00' }),
      });
      renderSyncStatus([syncStatusMock(buildSyncStatus({ recurringJobs: [job] }))]);
      await signIn();

      const [status, lastRun] = await jobRow('Synchro du catalogue TMDB');
      expect(status).toBe('En retardPassage précédent : OK');
      expect(lastRun).toBe('21/12/2026 04:00');
      expect(screen.queryByText('OK')).not.toBeInTheDocument();
    });

    it('shows a late job that has not run at all', async () => {
      const job = buildRecurringJob({ key: 'sync_tmdb', name: 'Synchro du catalogue TMDB', late: true, lastRun: null });
      renderSyncStatus([syncStatusMock(buildSyncStatus({ recurringJobs: [job] }))]);
      await signIn();

      expect((await jobRow('Synchro du catalogue TMDB'))[0]).toBe('En retardAucun passage depuis 8 jours');
    });

    it('explains where recurring jobs come from when there is none', async () => {
      renderSyncStatus([syncStatusMock(buildSyncStatus({ recurringJobs: [] }))]);
      await signIn();

      expect(await screen.findByText(/Aucun job récurrent/)).toBeInTheDocument();
    });
  });

  describe('recent failures', () => {
    it('lists the failures with their job, date and message', async () => {
      const failures = [
        buildJobFailure(),
        buildJobFailure({
          jobClass: 'EnrichOmdbJob',
          failedAt: '2026-12-20T05:00:00+01:00',
          error: 'EnrichOmdbJob::TooManyFailures: 5 titles failed in a row',
        }),
      ];
      renderSyncStatus([syncStatusMock(buildSyncStatus({ recentFailures: failures }))]);
      await signIn();

      const section = await screen.findByRole('region', { name: 'Échecs récents' });
      const items = within(section).getAllByRole('listitem');
      expect(items.map((item) => item.textContent)).toEqual([
        'SyncTmdbJob · 21/12/2026 04:01TmdbClient::Error: TMDB down',
        'EnrichOmdbJob · 20/12/2026 05:00EnrichOmdbJob::TooManyFailures: 5 titles failed in a row',
      ]);
    });

    it('says when nothing failed', async () => {
      renderSyncStatus([syncStatusMock()]);
      await signIn();

      const section = await screen.findByRole('region', { name: 'Échecs récents' });
      expect(within(section).getByText('Aucun échec.')).toBeInTheDocument();
    });
  });

  describe('quota and catalogue', () => {
    it("shows today's OMDb quota", async () => {
      renderSyncStatus([syncStatusMock()]);
      await signIn();

      const section = await screen.findByRole('region', { name: 'Quota et catalogue' });
      expect(within(section).getByText('Quota OMDb').nextSibling).toHaveTextContent("412 / 900 aujourd'hui");
    });

    it('shows the catalogue volumes and the ratings per source', async () => {
      renderSyncStatus([syncStatusMock()]);
      await signIn();

      const section = await screen.findByRole('region', { name: 'Quota et catalogue' });
      const figures = within(section)
        .getAllByRole('term')
        .map((term) => `${term.textContent} ${term.nextSibling?.textContent}`);
      expect(figures).toEqual([
        "Quota OMDb 412 / 900 aujourd'hui",
        'Films 268',
        'Séries 170',
        'Plateformes 45',
        'Notes IMDb 402',
        'Notes Rotten Tomatoes 210',
        'Notes Metacritic 226',
        'Notes TMDB 438',
      ]);
    });
  });

  describe('errors and refresh', () => {
    it('says the status could not be loaded, and tries again on demand', async () => {
      renderSyncStatus([syncStatusNetworkErrorMock(), syncStatusMock()]);
      const user = await signIn();

      expect(await screen.findByRole('alert')).toHaveTextContent("L'état des synchros n'a pas pu être chargé.");
      await user.click(screen.getByRole('button', { name: 'Réessayer' }));

      expect(await jobsTable()).toBeInTheDocument();
      expect(sessionStorage.getItem(STORAGE_KEY)).toBe('test-admin-password');
    });

    it('shows the current state again on demand', async () => {
      const later = buildSyncStatus({ omdbQuota: { __typename: 'ApiQuota', used: 900, limit: 900 } });
      renderSyncStatus([syncStatusMock(), syncStatusMock(later)]);
      const user = await signIn();
      await jobsTable();

      await user.click(screen.getByRole('button', { name: 'Actualiser' }));

      await waitFor(() => expect(screen.getByText("900 / 900 aujourd'hui")).toBeInTheDocument());
    });
  });

  it('asks search engines not to index the page', () => {
    renderSyncStatus();

    expect(document.head.querySelector('meta[name="robots"]')).toHaveAttribute('content', 'noindex, nofollow');
  });
});
