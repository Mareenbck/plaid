import { useEffect, useState } from 'react';

import useSyncStatus from '@graphql/sync-status/useSyncStatus';

import { forgetAdminPassword, readAdminPassword, storeAdminPassword } from './adminPassword.storage';
import { AdminPasswordForm } from './components/admin-password-form/AdminPasswordForm';
import { CatalogVolumes } from './components/catalog-volumes/CatalogVolumes';
import { RecentFailures } from './components/recent-failures/RecentFailures';
import { RecurringJobsTable } from './components/recurring-jobs-table/RecurringJobsTable';
import styles from './SyncStatusView.module.css';

// Admin page, not linked from the public pages and kept out of search engines (robots.txt, noindex).
// Protected by the admin password until accounts exist (phase 3).
export function SyncStatusView() {
  const [password, setPassword] = useState(readAdminPassword);
  const [rejection, setRejection] = useState<string>();

  function signIn(newPassword: string) {
    storeAdminPassword(newPassword);
    setRejection(undefined);
    setPassword(newPassword);
  }

  function reject(message: string) {
    forgetAdminPassword();
    setRejection(message);
    setPassword(null);
  }

  return (
    <div className={styles.page}>
      <meta
        name="robots"
        content="noindex, nofollow"
      />
      <h1 className={styles.heading}>État des synchros</h1>
      {password ? (
        // A new password is a new query: remounting drops the previous answer.
        <SyncStatusContent
          key={password}
          password={password}
          onRejected={reject}
        />
      ) : (
        <AdminPasswordForm
          onSubmit={signIn}
          error={rejection}
        />
      )}
    </div>
  );
}

type SyncStatusContentProps = {
  password: string;
  // Back to the password form, with this message.
  onRejected: (message: string) => void;
};

function SyncStatusContent({ password, onRejected }: SyncStatusContentProps) {
  const { status, loading, refreshing, forbidden, tooManyAttempts, error, refresh } = useSyncStatus(password);

  useEffect(() => {
    if (forbidden) {
      onRejected('Mot de passe incorrect');
    } else if (tooManyAttempts) {
      onRejected("Trop d'essais. Attendez une minute avant de réessayer.");
    }
  }, [forbidden, tooManyAttempts, onRejected]);

  if (loading || forbidden || tooManyAttempts) {
    return <p role="status">Chargement de l'état des synchros…</p>;
  }

  if (error || !status) {
    return (
      <div
        role="alert"
        className={styles.error}
      >
        <p>L'état des synchros n'a pas pu être chargé.</p>
        <RefreshButton
          label="Réessayer"
          refreshing={refreshing}
          onRefresh={refresh}
        />
      </div>
    );
  }

  return (
    <>
      <RefreshButton
        label="Actualiser"
        refreshing={refreshing}
        onRefresh={refresh}
      />
      <RecurringJobsTable
        jobs={status.recurringJobs}
        historyDays={status.historyDays}
      />
      <RecentFailures failures={status.recentFailures} />
      <CatalogVolumes
        catalog={status.catalog}
        omdbQuota={status.omdbQuota}
      />
    </>
  );
}

type RefreshButtonProps = {
  label: string;
  refreshing: boolean;
  onRefresh: () => void;
};

function RefreshButton({ label, refreshing, onRefresh }: RefreshButtonProps) {
  return (
    <button
      type="button"
      className={styles.refresh}
      disabled={refreshing}
      onClick={onRefresh}
    >
      {refreshing ? 'Actualisation…' : label}
    </button>
  );
}
