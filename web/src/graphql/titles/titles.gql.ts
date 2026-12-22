import { gql } from '@apollo/client';

export const TITLES_QUERY = gql`
  query Titles($kind: TitleKind, $platformSlugs: [String!], $first: Int, $after: String) {
    titles(kind: $kind, platformSlugs: $platformSlugs, first: $first, after: $after) {
      edges {
        cursor
        node {
          id
          kind
          title
          releaseYear
          posterUrl
          genres {
            id
            name
          }
          ratings {
            source
            score
          }
          availabilities {
            included
            offerTypes
            platform {
              id
              name
              logoUrl
            }
          }
        }
      }
      pageInfo {
        hasNextPage
        endCursor
      }
    }
  }
`;
