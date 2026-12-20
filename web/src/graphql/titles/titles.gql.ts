import { gql } from '@apollo/client';

export const TITLES_QUERY = gql`
  query Titles($kind: TitleKind, $first: Int, $after: String) {
    titles(kind: $kind, first: $first, after: $after) {
      edges {
        cursor
        node {
          id
          kind
          title
          releaseYear
          posterUrl
        }
      }
      pageInfo {
        hasNextPage
        endCursor
      }
    }
  }
`;
