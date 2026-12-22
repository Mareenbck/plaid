import type { RatingSource, TitleKind } from '@graphql/generated';
import type { TitleRating } from '@graphql/titles/titles.types';

import styles from './TitleRatings.module.css';

type RatingDisplay = {
  source: RatingSource;
  name: string;
  // Shown instead of the name when it would not fit on a card.
  shortName?: string;
  format: (score: number) => string;
  // Kinds the source rates; every kind when left out.
  kinds?: TitleKind[];
};

const OUT_OF_TEN = new Intl.NumberFormat('fr-FR', { minimumFractionDigits: 1, maximumFractionDigits: 1 });
const OUT_OF_HUNDRED = new Intl.NumberFormat('fr-FR', { maximumFractionDigits: 0 });
const PERCENT = new Intl.NumberFormat('fr-FR', { style: 'percent', maximumFractionDigits: 0 });

// Every source that rates the title's kind is listed, in this order; a missing rating shows "—".
// IMDb and TMDB, which rate films and series alike, come first: the first row lines up on every card, series only
// lack the second one. Rotten Tomatoes and Metacritic never rate series (OMDb has none, spike 1.0): a dash there would
// mean "not known yet" when there is nothing to know.
// Each rating is shown on its own source's scale (IMDb 8,7 and not 87): the scale people know.
const RATINGS: RatingDisplay[] = [
  { source: 'IMDB', name: 'IMDb', format: (score) => OUT_OF_TEN.format(score / 10) },
  { source: 'TMDB', name: 'TMDB', format: (score) => OUT_OF_TEN.format(score / 10) },
  {
    source: 'ROTTEN_TOMATOES',
    name: 'Rotten Tomatoes',
    shortName: 'RT',
    format: (score) => PERCENT.format(score / 100),
    kinds: ['MOVIE'],
  },
  {
    source: 'METACRITIC',
    name: 'Metacritic',
    shortName: 'MC',
    format: (score) => OUT_OF_HUNDRED.format(score),
    kinds: ['MOVIE'],
  },
];

type TitleRatingsProps = {
  kind: TitleKind;
  ratings: TitleRating[];
};

export function TitleRatings({ kind, ratings }: TitleRatingsProps) {
  const displays = RATINGS.filter(({ kinds }) => !kinds || kinds.includes(kind));

  return (
    <ul
      className={styles.ratings}
      aria-label="Notes"
    >
      {displays.map(({ source, name, shortName, format }) => {
        const rating = ratings.find((candidate) => candidate.source === source);
        return (
          <li
            key={source}
            className={styles.rating}
          >
            <SourceName
              name={name}
              shortName={shortName}
            />{' '}
            {rating ? <span className={styles.value}>{format(rating.score)}</span> : <MissingRating />}
          </li>
        );
      })}
    </ul>
  );
}

function SourceName({ name, shortName }: { name: string; shortName?: string }) {
  if (!shortName) {
    return <span className={styles.source}>{name}</span>;
  }

  return (
    <span
      className={styles.source}
      title={name}
    >
      <span aria-hidden="true">{shortName}</span>
      <span className={styles.visuallyHidden}>{name}</span>
    </span>
  );
}

function MissingRating() {
  return (
    <>
      <span
        className={styles.missing}
        aria-hidden="true"
      >
        —
      </span>
      <span className={styles.visuallyHidden}>non disponible</span>
    </>
  );
}
