/** Internal type. DO NOT USE DIRECTLY. */
type Exact<T extends { [key: string]: unknown }> = { [K in keyof T]: T[K] };
/** Internal type. DO NOT USE DIRECTLY. */
export type Incremental<T> = T | { [P in keyof T]?: P extends ' $fragmentName' | '__typename' ? T[P] : never };
/** What became of a job run. */
export type JobRunStatus =
  /** Stopped on an error. */
  | 'FAILED'
  /** Running now. */
  | 'RUNNING'
  /** Finished without error. */
  | 'SUCCEEDED'
  /** Enqueued, not started yet. */
  | 'WAITING';

/** How a title is offered on a platform. */
export type OfferType =
  /** Free with ads. */
  | 'ADS'
  /** To buy. */
  | 'BUY'
  /** Free. */
  | 'FREE'
  /** To rent. */
  | 'RENT'
  /** Included in a subscription. */
  | 'SUBSCRIPTION';

/** Where a rating comes from. */
export type RatingSource =
  /** IMDb users, out of 10. */
  | 'IMDB'
  /** Metacritic critics, out of 100. Films only. */
  | 'METACRITIC'
  /** Rotten Tomatoes critics, in percent. Films only. */
  | 'ROTTEN_TOMATOES'
  /** TMDB users, out of 10. */
  | 'TMDB';

/** Whether a title is a film or a series. */
export type TitleKind =
  /** A film. */
  | 'MOVIE'
  /** A series (rated as a whole, not per season). */
  | 'SERIES';

export type PlatformsQueryVariables = Exact<{ [key: string]: never; }>;


export type PlatformsQuery = { __typename: 'Query', platforms: Array<{ __typename: 'Platform', id: string, name: string, slug: string, featured: boolean, logoUrl: string | null }> };

export type SyncStatusQueryVariables = Exact<{ [key: string]: never; }>;


export type SyncStatusQuery = { __typename: 'Query', syncStatus: { __typename: 'SyncStatus', historyDays: number, recurringJobs: Array<{ __typename: 'RecurringJob', key: string, name: string, schedule: string, nextRunAt: string | null, late: boolean, lastRun: { __typename: 'JobRun', status: JobRunStatus, startedAt: string | null, finishedAt: string | null, durationSeconds: number | null, error: string | null } | null }>, recentFailures: Array<{ __typename: 'JobFailure', jobClass: string, failedAt: string, error: string }>, omdbQuota: { __typename: 'ApiQuota', used: number, limit: number }, catalog: { __typename: 'CatalogVolumes', movies: number, series: number, platforms: number, ratings: Array<{ __typename: 'RatingCount', source: RatingSource, count: number }> } } };

export type TitlesQueryVariables = Exact<{
  kind?: TitleKind | null | undefined;
  platformSlugs?: Array<string> | string | null | undefined;
  first?: number | null | undefined;
  after?: string | null | undefined;
}>;


export type TitlesQuery = { __typename: 'Query', titles: { __typename: 'TitleConnection', edges: Array<{ __typename: 'TitleEdge', cursor: string, node: { __typename: 'Title', id: string, kind: TitleKind, title: string, releaseYear: number | null, posterUrl: string | null, genres: Array<{ __typename: 'Genre', id: string, name: string }>, ratings: Array<{ __typename: 'Rating', source: RatingSource, score: number }>, availabilities: Array<{ __typename: 'Availability', included: boolean, offerTypes: Array<OfferType>, platform: { __typename: 'Platform', id: string, name: string, logoUrl: string | null } }> } }>, pageInfo: { __typename: 'PageInfo', hasNextPage: boolean, endCursor: string | null } } };
