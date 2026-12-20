import type { TitlesQuery } from '@graphql/generated';

export type CatalogTitle = TitlesQuery['titles']['edges'][number]['node'];
