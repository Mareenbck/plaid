import { useEffect } from 'react';
import { useSearchParams } from 'react-router';

import type { TitleKind } from '@graphql/generated';
import usePlatforms from '@graphql/platforms/usePlatforms';
import type { CatalogTitle } from '@graphql/titles/titles.types';
import useTitles from '@graphql/titles/useTitles';

import { kindFromUrlValue, platformSlugsFromUrlValues, urlValueFromKind } from './catalog.constants';
import styles from './CatalogView.module.css';
import { KindFilter } from './components/kind-filter/KindFilter';
import { PlatformFilter } from './components/platform-filter/PlatformFilter';
import { TitleCard } from './components/title-card/TitleCard';

const KIND_PARAM = 'type';
const PLATFORM_PARAM = 'platform';

const EMPTY_MESSAGES: Record<TitleKind | 'ALL', string> = {
  ALL: 'Le catalogue est vide.',
  MOVIE: 'Aucun film dans le catalogue.',
  SERIES: 'Aucune série dans le catalogue.',
};

const EMPTY_ON_PLATFORMS_MESSAGES: Record<TitleKind | 'ALL', string> = {
  ALL: 'Aucun titre sur les plateformes choisies.',
  MOVIE: 'Aucun film sur les plateformes choisies.',
  SERIES: 'Aucune série sur les plateformes choisies.',
};

type CatalogFilters = {
  kind: TitleKind | undefined;
  platformSlugs: string[];
};

// Both filters are written together, so that each one keeps the other in the URL.
function searchParamsFor({ kind, platformSlugs }: CatalogFilters) {
  const params = new URLSearchParams();
  const kindUrlValue = kind && urlValueFromKind(kind);
  if (kindUrlValue) {
    params.set(KIND_PARAM, kindUrlValue);
  }
  platformSlugs.forEach((platformSlug) => params.append(PLATFORM_PARAM, platformSlug));
  return params;
}

// Temporary page used to check the catalogue data during phase 1; the weekly top 10 replaces it in phase 2.
export function CatalogView() {
  const [searchParams, setSearchParams] = useSearchParams();
  const kind = kindFromUrlValue(searchParams.get(KIND_PARAM));
  const platformSlugs = useKnownPlatformSlugs(platformSlugsFromUrlValues(searchParams.getAll(PLATFORM_PARAM)));
  const hasUnknownPlatforms = platformSlugs.length < searchParams.getAll(PLATFORM_PARAM).length;

  // A platform in the URL that the filter does not offer (e.g. an old link to a platform without titles left)
  // would be an invisible filter: it is dropped from the URL, like values that are not slugs, without adding
  // a history entry.
  useEffect(() => {
    if (hasUnknownPlatforms) {
      setSearchParams(searchParamsFor({ kind, platformSlugs }), { replace: true });
    }
  }, [hasUnknownPlatforms, kind, platformSlugs, setSearchParams]);

  function updateFilters(filters: CatalogFilters) {
    setSearchParams(searchParamsFor(filters));
  }

  return (
    <section className={styles.catalog}>
      <header className={styles.header}>
        <div>
          <h1 className={styles.heading}>Catalogue</h1>
          <p className={styles.intro}>Page provisoire pour vérifier les données, en attendant le top 10.</p>
        </div>
        <KindFilter
          selected={kind}
          onChange={(newKind) => updateFilters({ kind: newKind, platformSlugs })}
        />
      </header>
      <PlatformFilter
        selected={platformSlugs}
        onChange={(newPlatformSlugs) => updateFilters({ kind, platformSlugs: newPlatformSlugs })}
      />
      {/* A new list per filter: its state (e.g. a failed "Voir plus") must not leak into the next one. */}
      <CatalogContent
        key={`${kind ?? 'ALL'}|${platformSlugs.join(',')}`}
        kind={kind}
        platformSlugs={platformSlugs}
      />
    </section>
  );
}

function CatalogContent({ kind, platformSlugs }: CatalogFilters) {
  const { titles, hasMore, loading, loadingMore, error, loadMoreFailed, loadMore } = useTitles({ kind, platformSlugs });

  useEffect(() => {
    if (error) {
      console.error('Titles query failed', error);
    }
  }, [error]);

  if (loading) {
    return <p role="status">Chargement du catalogue…</p>;
  }

  if (error) {
    return <p role="alert">Impossible de charger le catalogue. Réessaie dans quelques instants.</p>;
  }

  if (titles.length === 0) {
    const messages = platformSlugs.length > 0 ? EMPTY_ON_PLATFORMS_MESSAGES : EMPTY_MESSAGES;
    return <p className={styles.empty}>{messages[kind ?? 'ALL']}</p>;
  }

  return (
    <>
      <TitleGrid titles={titles} />
      {loadMoreFailed && <p role="alert">Impossible de charger la suite du catalogue. Réessaie.</p>}
      {hasMore && (
        <button
          type="button"
          className={styles.loadMore}
          onClick={loadMore}
          disabled={loadingMore}
        >
          {loadingMore ? 'Chargement…' : 'Voir plus'}
        </button>
      )}
    </>
  );
}

function TitleGrid({ titles }: { titles: CatalogTitle[] }) {
  return (
    <ul className={styles.grid}>
      {titles.map((title) => (
        <li key={title.id}>
          <TitleCard title={title} />
        </li>
      ))}
    </ul>
  );
}

// The slugs of the URL that match a platform of the filter. While the platforms load, or if they cannot be loaded,
// the URL is kept as it is: a network error must not erase the selection.
function useKnownPlatformSlugs(urlSlugs: string[]) {
  const { platforms, loading, error } = usePlatforms();

  if (loading || error) {
    return urlSlugs;
  }
  return urlSlugs.filter((slug) => platforms.some((platform) => platform.slug === slug));
}
