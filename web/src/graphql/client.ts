import { ApolloClient, HttpLink, InMemoryCache } from '@apollo/client';

// In development, Vite proxies /graphql to the Rails API (see vite.config.ts).
export const apolloClient = new ApolloClient({
  link: new HttpLink({ uri: '/graphql' }),
  cache: new InMemoryCache(),
});
