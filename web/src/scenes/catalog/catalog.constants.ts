import type { TitleKind } from '@graphql/generated';

// Value of the `type` search param in the URL (?type=series), mapped to the GraphQL kind.
// The only place that knows how a kind is written in the URL.
const KIND_BY_URL_VALUE = {
  movie: 'MOVIE',
  series: 'SERIES',
} as const satisfies Record<string, TitleKind>;

type KindUrlValue = keyof typeof KIND_BY_URL_VALUE;

// The URL is untrusted input: `Object.hasOwn` rejects inherited keys such as "constructor" or "toString".
function isKindUrlValue(value: string | null): value is KindUrlValue {
  return value !== null && Object.hasOwn(KIND_BY_URL_VALUE, value);
}

export function kindFromUrlValue(value: string | null): TitleKind | undefined {
  return isKindUrlValue(value) ? KIND_BY_URL_VALUE[value] : undefined;
}

export function urlValueFromKind(kind: TitleKind): string | undefined {
  return Object.entries(KIND_BY_URL_VALUE).find(([, urlKind]) => urlKind === kind)?.[0];
}

export const KIND_LABELS: Record<TitleKind, string> = {
  MOVIE: 'Film',
  SERIES: 'Série',
};
