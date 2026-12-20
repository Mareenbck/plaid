import { useEffect } from 'react';
import { useSearchParams } from 'react-router';

import type { TitleKind } from '@graphql/generated';
import type { CatalogTitle } from '@graphql/titles/titles.types';
import useTitles from '@graphql/titles/useTitles';

import { kindFromUrlValue, urlValueFromKind } from './catalog.constants';
import styles from './CatalogView.module.css';
import { KindFilter } from './components/kind-filter/KindFilter';
import { TitleCard } from './components/title-card/TitleCard';

const KIND_PARAM = 'type';

const EMPTY_MESSAGES: Record<TitleKind | 'ALL', string> = {
  ALL: 'Le catalogue est vide.',
  MOVIE: 'Aucun film dans le catalogue.',
  SERIES: 'Aucune série dans le catalogue.',
};

// Temporary page used to check the catalogue data during phase 1; the weekly top 10 replaces it in phase 2.
export function CatalogView() {
  const [searchParams, setSearchParams] = useSearchParams();
  const kind = kindFromUrlValue(searchParams.get(KIND_PARAM));

  function selectKind(newKind: TitleKind | undefined) {
    const urlValue = newKind && urlValueFromKind(newKind);
    setSearchParams(urlValue ? { [KIND_PARAM]: urlValue } : {});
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
          onChange={selectKind}
        />
      </header>
      {/* A new list per kind: its state (e.g. a failed "Voir plus") must not leak into the next filter. */}
      <CatalogContent
        key={kind ?? 'ALL'}
        kind={kind}
      />
    </section>
  );
}

function CatalogContent({ kind }: { kind: TitleKind | undefined }) {
  const { titles, hasMore, loading, loadingMore, error, loadMoreFailed, loadMore } = useTitles(kind);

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
    return <p className={styles.empty}>{EMPTY_MESSAGES[kind ?? 'ALL']}</p>;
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
