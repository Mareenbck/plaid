import { GraphQLError } from 'graphql';

import type { MockLink } from '@apollo/client/testing';

import type { PingQuery } from '@graphql/generated';
import { PING_QUERY } from '@graphql/status/status.gql';

export const pingSuccessMock: MockLink.MockedResponse<PingQuery> = {
  request: { query: PING_QUERY },
  result: { data: { ping: 'pong' } },
};

export const pingNetworkErrorMock: MockLink.MockedResponse<PingQuery> = {
  request: { query: PING_QUERY },
  error: new Error('Failed to fetch'),
};

export const pingGraphQLErrorMock: MockLink.MockedResponse<PingQuery> = {
  request: { query: PING_QUERY },
  result: { errors: [new GraphQLError('Internal server error')] },
};
