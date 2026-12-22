import { gql } from '@apollo/client';

export const PLATFORMS_QUERY = gql`
  query Platforms {
    platforms {
      id
      name
      slug
      featured
      logoUrl
    }
  }
`;
