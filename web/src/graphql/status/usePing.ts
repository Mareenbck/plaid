import { useQuery } from '@apollo/client/react';

import type { PingQuery, PingQueryVariables } from '../../@types/graphql';
import { PING_QUERY } from './status.gql';

export default function usePing() {
  return useQuery<PingQuery, PingQueryVariables>(PING_QUERY);
}
