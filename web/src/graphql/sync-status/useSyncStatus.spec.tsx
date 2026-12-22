import type { ReactNode } from 'react';
import { of } from 'rxjs';

import { renderHook, waitFor } from '@testing-library/react';

import { ApolloClient, ApolloLink, InMemoryCache } from '@apollo/client';
import { ApolloProvider } from '@apollo/client/react';

import { buildSyncStatus } from '@graphql/sync-status/syncStatus.mocks';
import useSyncStatus from '@graphql/sync-status/useSyncStatus';

// A client that records the headers of each request and answers with a sync status.
function recordingClient(sentHeaders: Record<string, string>[]) {
  const link = new ApolloLink((operation) => {
    sentHeaders.push(operation.getContext().headers);
    return of({ data: { __typename: 'Query', syncStatus: buildSyncStatus() } });
  });
  return new ApolloClient({ link, cache: new InMemoryCache() });
}

function renderUseSyncStatus(password: string | null, sentHeaders: Record<string, string>[]) {
  const client = recordingClient(sentHeaders);
  function Wrapper({ children }: { children: ReactNode }) {
    return <ApolloProvider client={client}>{children}</ApolloProvider>;
  }
  return renderHook(() => useSyncStatus(password), { wrapper: Wrapper });
}

describe('useSyncStatus', () => {
  it('sends the admin password in the X-Admin-Password header', async () => {
    const sentHeaders: Record<string, string>[] = [];

    const { result } = renderUseSyncStatus('test-admin-password', sentHeaders);

    await waitFor(() => expect(result.current.status).not.toBeNull());
    expect(sentHeaders).toEqual([{ 'X-Admin-Password': 'test-admin-password' }]);
  });

  it('asks nothing without a password', () => {
    const sentHeaders: Record<string, string>[] = [];

    const { result } = renderUseSyncStatus(null, sentHeaders);

    expect(sentHeaders).toEqual([]);
    expect(result.current).toMatchObject({ status: null, loading: false, forbidden: false, tooManyAttempts: false });
  });
});
