import { GraphQLError } from 'graphql';

import type { MockLink } from '@apollo/client/testing';

import type { TitleKind, TitlesQuery, TitlesQueryVariables } from '@graphql/generated';
import { TITLES_QUERY } from '@graphql/titles/titles.gql';
import type { CatalogTitle } from '@graphql/titles/titles.types';

export function buildGenre(id: string, name: string): CatalogTitle['genres'][number] {
  return { __typename: 'Genre', id, name };
}

type TitlesMockOptions = {
  kind?: TitleKind;
  after?: string;
  titles: CatalogTitle[];
  hasNextPage?: boolean;
};

export function buildTitle(overrides: Partial<CatalogTitle> & Pick<CatalogTitle, 'id' | 'title'>): CatalogTitle {
  return {
    __typename: 'Title',
    kind: 'MOVIE',
    releaseYear: 2020,
    posterUrl: `https://image.tmdb.org/t/p/w342/${overrides.id}.jpg`,
    genres: [],
    ...overrides,
  };
}

// `count` films named "Titre <start>", "Titre <start + 1>"…, with ids following the same numbering.
export function buildTitles(count: number, start = 1): CatalogTitle[] {
  return Array.from({ length: count }, (_, index) =>
    buildTitle({ id: String(start + index), title: `Titre ${start + index}` }),
  );
}

function variablesFor(kind?: TitleKind, after?: string): TitlesQueryVariables {
  return { kind, first: 20, ...(after ? { after } : {}) };
}

export function titlesMock({
  kind,
  after,
  titles,
  hasNextPage = false,
}: TitlesMockOptions): MockLink.MockedResponse<TitlesQuery, TitlesQueryVariables> {
  return {
    request: { query: TITLES_QUERY, variables: variablesFor(kind, after) },
    result: {
      data: {
        __typename: 'Query',
        titles: {
          __typename: 'TitleConnection',
          edges: titles.map((node) => ({ __typename: 'TitleEdge', cursor: `cursor-${node.id}`, node })),
          pageInfo: {
            __typename: 'PageInfo',
            hasNextPage,
            endCursor: titles.length ? `cursor-${titles[titles.length - 1].id}` : null,
          },
        },
      },
    },
  };
}

export function titlesNetworkErrorMock(
  options: { kind?: TitleKind; after?: string } = {},
): MockLink.MockedResponse<TitlesQuery, TitlesQueryVariables> {
  return {
    request: { query: TITLES_QUERY, variables: variablesFor(options.kind, options.after) },
    error: new Error('Failed to fetch'),
  };
}

export function titlesGraphQLErrorMock(): MockLink.MockedResponse<TitlesQuery, TitlesQueryVariables> {
  return {
    request: { query: TITLES_QUERY, variables: variablesFor() },
    result: { errors: [new GraphQLError('Internal server error')] },
  };
}
