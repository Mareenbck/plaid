import { GraphQLError } from 'graphql';

import { ServerError } from '@apollo/client';
import type { MockLink } from '@apollo/client/testing';

import type { SyncStatusQuery } from '@graphql/generated';
import { SYNC_STATUS_QUERY } from '@graphql/sync-status/syncStatus.gql';
import type {
  CatalogVolumes,
  JobFailure,
  JobRun,
  RecurringJob,
  SyncStatus,
} from '@graphql/sync-status/syncStatus.types';

export function buildJobRun(overrides: Partial<JobRun> = {}): JobRun {
  return {
    __typename: 'JobRun',
    status: 'SUCCEEDED',
    startedAt: '2026-12-22T04:00:00+01:00',
    finishedAt: '2026-12-22T04:12:00+01:00',
    durationSeconds: 720,
    error: null,
    ...overrides,
  };
}

export function buildRecurringJob(overrides: Partial<RecurringJob> & Pick<RecurringJob, 'key' | 'name'>): RecurringJob {
  return {
    __typename: 'RecurringJob',
    schedule: 'every day at 4am Europe/Paris',
    nextRunAt: '2026-12-23T04:00:00+01:00',
    lastRun: buildJobRun(),
    late: false,
    ...overrides,
  };
}

export function buildJobFailure(overrides: Partial<JobFailure> = {}): JobFailure {
  return {
    __typename: 'JobFailure',
    jobClass: 'SyncTmdbJob',
    failedAt: '2026-12-21T04:01:00+01:00',
    error: 'TmdbClient::Error: TMDB down',
    ...overrides,
  };
}

export function buildCatalogVolumes(overrides: Partial<CatalogVolumes> = {}): CatalogVolumes {
  return {
    __typename: 'CatalogVolumes',
    movies: 268,
    series: 170,
    platforms: 45,
    ratings: [
      { __typename: 'RatingCount', source: 'IMDB', count: 402 },
      { __typename: 'RatingCount', source: 'ROTTEN_TOMATOES', count: 210 },
      { __typename: 'RatingCount', source: 'METACRITIC', count: 226 },
      { __typename: 'RatingCount', source: 'TMDB', count: 438 },
    ],
    ...overrides,
  };
}

export function buildSyncStatus(overrides: Partial<SyncStatus> = {}): SyncStatus {
  return {
    __typename: 'SyncStatus',
    historyDays: 8,
    recurringJobs: [buildRecurringJob({ key: 'sync_tmdb', name: 'Synchro du catalogue TMDB' })],
    recentFailures: [],
    omdbQuota: { __typename: 'ApiQuota', used: 412, limit: 900 },
    catalog: buildCatalogVolumes(),
    ...overrides,
  };
}

export function syncStatusMock(
  status: SyncStatus = buildSyncStatus(),
): MockLink.MockedResponse<SyncStatusQuery, Record<string, never>> {
  return {
    request: { query: SYNC_STATUS_QUERY },
    result: { data: { __typename: 'Query', syncStatus: status } },
  };
}

// What the API answers to a missing or wrong admin password.
export function syncStatusForbiddenMock(): MockLink.MockedResponse<SyncStatusQuery, Record<string, never>> {
  return {
    request: { query: SYNC_STATUS_QUERY },
    result: {
      errors: [new GraphQLError('Admin password missing or wrong', { extensions: { code: 'FORBIDDEN' } })],
    },
  };
}

export function syncStatusNetworkErrorMock(): MockLink.MockedResponse<SyncStatusQuery, Record<string, never>> {
  return {
    request: { query: SYNC_STATUS_QUERY },
    error: new Error('Failed to fetch'),
  };
}

// What the API answers past its limit of admin password tries.
export function syncStatusTooManyAttemptsMock(): MockLink.MockedResponse<SyncStatusQuery, Record<string, never>> {
  return {
    request: { query: SYNC_STATUS_QUERY },
    error: new ServerError('Response not successful: Received status code 429', {
      response: new Response('', { status: 429 }),
      bodyText: '',
    }),
  };
}
