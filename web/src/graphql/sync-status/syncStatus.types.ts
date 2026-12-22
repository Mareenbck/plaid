import type { SyncStatusQuery } from '@graphql/generated';

export type SyncStatus = SyncStatusQuery['syncStatus'];
export type RecurringJob = SyncStatus['recurringJobs'][number];
export type JobRun = NonNullable<RecurringJob['lastRun']>;
export type JobFailure = SyncStatus['recentFailures'][number];
export type CatalogVolumes = SyncStatus['catalog'];
