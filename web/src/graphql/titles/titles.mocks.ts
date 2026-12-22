import { GraphQLError } from 'graphql';

import type { MockLink } from '@apollo/client/testing';

import type { OfferType, RatingSource, TitleKind, TitlesQuery, TitlesQueryVariables } from '@graphql/generated';
import type { FilterPlatform } from '@graphql/platforms/platforms.types';
import { TITLES_QUERY } from '@graphql/titles/titles.gql';
import type { CatalogTitle, TitleAvailability, TitleRating } from '@graphql/titles/titles.types';

export function buildGenre(id: string, name: string): CatalogTitle['genres'][number] {
  return { __typename: 'Genre', id, name };
}

const INCLUDED_OFFER_TYPES: OfferType[] = ['SUBSCRIPTION', 'FREE', 'ADS'];

export function buildAvailability(
  { id, name, logoUrl }: FilterPlatform,
  offerTypes: OfferType[] = ['SUBSCRIPTION'],
): TitleAvailability {
  return {
    __typename: 'Availability',
    platform: { __typename: 'Platform', id, name, logoUrl },
    offerTypes,
    included: offerTypes.some((offerType) => INCLUDED_OFFER_TYPES.includes(offerType)),
  };
}

// `score` on the 0-100 scale: IMDb 8.7 is 87.
export function buildRating(source: RatingSource, score: number): TitleRating {
  return { __typename: 'Rating', source, score };
}

type TitlesFilters = {
  kind?: TitleKind;
  platformSlugs?: string[];
  after?: string;
};

type TitlesMockOptions = TitlesFilters & {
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
    ratings: [],
    availabilities: [],
    ...overrides,
  };
}

// `count` films named "Titre <start>", "Titre <start + 1>"…, with ids following the same numbering.
export function buildTitles(count: number, start = 1): CatalogTitle[] {
  return Array.from({ length: count }, (_, index) =>
    buildTitle({ id: String(start + index), title: `Titre ${start + index}` }),
  );
}

function variablesFor({ kind, platformSlugs, after }: TitlesFilters): TitlesQueryVariables {
  return { kind, platformSlugs, first: 20, ...(after ? { after } : {}) };
}

export function titlesMock({
  titles,
  hasNextPage = false,
  ...filters
}: TitlesMockOptions): MockLink.MockedResponse<TitlesQuery, TitlesQueryVariables> {
  return {
    request: { query: TITLES_QUERY, variables: variablesFor(filters) },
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
  filters: TitlesFilters = {},
): MockLink.MockedResponse<TitlesQuery, TitlesQueryVariables> {
  return {
    request: { query: TITLES_QUERY, variables: variablesFor(filters) },
    error: new Error('Failed to fetch'),
  };
}

export function titlesGraphQLErrorMock(): MockLink.MockedResponse<TitlesQuery, TitlesQueryVariables> {
  return {
    request: { query: TITLES_QUERY, variables: variablesFor({}) },
    result: { errors: [new GraphQLError('Internal server error')] },
  };
}
