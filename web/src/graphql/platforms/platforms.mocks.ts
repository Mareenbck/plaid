import { GraphQLError } from 'graphql';

import type { MockLink } from '@apollo/client/testing';

import type { PlatformsQuery } from '@graphql/generated';
import { PLATFORMS_QUERY } from '@graphql/platforms/platforms.gql';
import type { FilterPlatform } from '@graphql/platforms/platforms.types';

type BuildPlatformOptions = {
  featured?: boolean;
  logoUrl?: string | null;
};

// Ids follow TMDB's provider ids, slugs the API's (e.g. "canal-plus").
export function buildPlatform(
  id: string,
  slug: string,
  name: string,
  { featured = true, logoUrl = `https://image.tmdb.org/t/p/w92/${slug}.jpg` }: BuildPlatformOptions = {},
): FilterPlatform {
  return { __typename: 'Platform', id, slug, name, featured, logoUrl };
}

export const netflix = buildPlatform('8', 'netflix', 'Netflix');
export const canalPlus = buildPlatform('381', 'canal-plus', 'Canal+');
export const hboMax = buildPlatform('1899', 'hbo-max', 'HBO Max');
export const shahid = buildPlatform('1715', 'shahid-vip', 'Shahid VIP', { featured: false });
export const hayu = buildPlatform('223', 'hayu', 'Hayu', { featured: false });

export function platformsMock(
  platforms: FilterPlatform[] = [netflix, canalPlus, shahid, hboMax, hayu],
): MockLink.MockedResponse<PlatformsQuery> {
  return {
    request: { query: PLATFORMS_QUERY },
    result: { data: { __typename: 'Query', platforms } },
  };
}

export function platformsErrorMock(): MockLink.MockedResponse<PlatformsQuery> {
  return {
    request: { query: PLATFORMS_QUERY },
    result: { errors: [new GraphQLError('Internal server error')] },
  };
}
