import type { TitlesQuery } from '@graphql/generated';

export type CatalogTitle = TitlesQuery['titles']['edges'][number]['node'];
export type TitleAvailability = CatalogTitle['availabilities'][number];
export type TitleRating = CatalogTitle['ratings'][number];
