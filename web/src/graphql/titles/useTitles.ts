import { useState } from 'react';

import { NetworkStatus } from '@apollo/client';
import { useQuery } from '@apollo/client/react';

import type { TitleKind, TitlesQuery, TitlesQueryVariables } from '@graphql/generated';
import { TITLES_QUERY } from '@graphql/titles/titles.gql';

export const TITLES_PAGE_SIZE = 20;

type TitlesFilters = {
  kind: TitleKind | undefined;
  // Slugs of the main platforms; empty for every platform.
  platformSlugs: string[];
};

export default function useTitles({ kind, platformSlugs }: TitlesFilters) {
  const [loadMoreFailed, setLoadMoreFailed] = useState(false);
  const { data, error, networkStatus, fetchMore } = useQuery<TitlesQuery, TitlesQueryVariables>(TITLES_QUERY, {
    variables: { kind, platformSlugs: platformSlugs.length > 0 ? platformSlugs : undefined, first: TITLES_PAGE_SIZE },
    notifyOnNetworkStatusChange: true,
  });

  const pageInfo = data?.titles.pageInfo;

  async function loadMore() {
    setLoadMoreFailed(false);
    try {
      await fetchMore({ variables: { after: pageInfo?.endCursor } });
    } catch (fetchMoreError) {
      console.error('Loading more titles failed', fetchMoreError);
      setLoadMoreFailed(true);
    }
  }

  return {
    titles: data?.titles.edges.map((edge) => edge.node) ?? [],
    hasMore: pageInfo?.hasNextPage ?? false,
    loading: !data && !error,
    loadingMore: networkStatus === NetworkStatus.fetchMore,
    error: data ? undefined : error,
    loadMoreFailed,
    loadMore,
  };
}
