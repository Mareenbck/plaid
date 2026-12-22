import { useQuery } from '@apollo/client/react';

import type { PlatformsQuery } from '@graphql/generated';
import { PLATFORMS_QUERY } from '@graphql/platforms/platforms.gql';

// Main platforms with titles included now, in TMDB's order for France.
export default function usePlatforms() {
  const { data, error } = useQuery<PlatformsQuery>(PLATFORMS_QUERY);

  return {
    platforms: data?.platforms ?? [],
    loading: !data && !error,
    error,
  };
}
