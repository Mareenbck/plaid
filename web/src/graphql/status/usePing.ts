import { useQuery } from '@apollo/client/react';

import type { PingQuery, PingQueryVariables } from '@graphql/generated';
import { PING_QUERY } from '@graphql/status/status.gql';

export default function usePing() {
  return useQuery<PingQuery, PingQueryVariables>(PING_QUERY);
}
