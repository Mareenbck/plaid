import { ApolloClient, HttpLink, InMemoryCache } from '@apollo/client';
import { relayStylePagination } from '@apollo/client/utilities';

// Shared with the tests (see testUtils.tsx) so they paginate like the app.
export function createCache() {
  return new InMemoryCache({
    typePolicies: {
      Query: {
        fields: {
          // "Voir plus" appends the next page; each kind (films, series, all) is its own list.
          titles: relayStylePagination(['kind']),
        },
      },
    },
  });
}

// In development, Vite proxies /graphql to the Rails API (see vite.config.ts).
export const apolloClient = new ApolloClient({
  link: new HttpLink({ uri: '/graphql' }),
  cache: createCache(),
});
