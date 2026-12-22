import { CombinedGraphQLErrors, NetworkStatus, ServerError } from '@apollo/client';
import { useQuery } from '@apollo/client/react';

import type { SyncStatusQuery } from '@graphql/generated';
import { SYNC_STATUS_QUERY } from '@graphql/sync-status/syncStatus.gql';

// Header the API reads the admin password from (see AdminAccess on the API side).
export const ADMIN_PASSWORD_HEADER = 'X-Admin-Password';

// Health of the background jobs, for the admin. Nothing is asked until there is a password.
// `forbidden` (wrong password) and `tooManyAttempts` (the API limits password tries, 429) are told apart from
// any other failure.
export default function useSyncStatus(password: string | null) {
  const { data, error, refetch, networkStatus } = useQuery<SyncStatusQuery>(SYNC_STATUS_QUERY, {
    skip: !password,
    // Always the current state: this page is about what changed since last time.
    fetchPolicy: 'network-only',
    notifyOnNetworkStatusChange: true,
    context: { headers: { [ADMIN_PASSWORD_HEADER]: password ?? '' } },
  });
  const forbidden =
    CombinedGraphQLErrors.is(error) && error.errors.some(({ extensions }) => extensions?.code === 'FORBIDDEN');
  const tooManyAttempts = ServerError.is(error) && error.statusCode === 429;

  return {
    status: data?.syncStatus ?? null,
    loading: Boolean(password) && !data && !error,
    refreshing: networkStatus === NetworkStatus.refetch,
    forbidden,
    tooManyAttempts,
    error: forbidden || tooManyAttempts ? undefined : error,
    refresh: () => refetch(),
  };
}
