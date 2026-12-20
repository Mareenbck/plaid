/** Internal type. DO NOT USE DIRECTLY. */
type Exact<T extends { [key: string]: unknown }> = { [K in keyof T]: T[K] };
/** Internal type. DO NOT USE DIRECTLY. */
export type Incremental<T> = T | { [P in keyof T]?: P extends ' $fragmentName' | '__typename' ? T[P] : never };
/** Whether a title is a film or a series. */
export type TitleKind =
  /** A film. */
  | 'MOVIE'
  /** A series (rated as a whole, not per season). */
  | 'SERIES';

export type TitlesQueryVariables = Exact<{
  kind?: TitleKind | null | undefined;
  first?: number | null | undefined;
  after?: string | null | undefined;
}>;


export type TitlesQuery = { __typename: 'Query', titles: { __typename: 'TitleConnection', edges: Array<{ __typename: 'TitleEdge', cursor: string, node: { __typename: 'Title', id: string, kind: TitleKind, title: string, releaseYear: number | null, posterUrl: string | null, genres: Array<{ __typename: 'Genre', id: string, name: string }> } }>, pageInfo: { __typename: 'PageInfo', hasNextPage: boolean, endCursor: string | null } } };
