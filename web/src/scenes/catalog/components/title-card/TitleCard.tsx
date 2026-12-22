import type { CatalogTitle, TitleAvailability } from '@graphql/titles/titles.types';

import { KIND_LABELS } from '../../catalog.constants';
import { TitleRatings } from '../title-ratings/TitleRatings';
import styles from './TitleCard.module.css';

// More would not fit on a card: the first genres are the main ones (TMDB order).
const MAX_GENRES = 3;
// Same for the platforms, which come in TMDB's order for France.
const MAX_PLATFORMS = 4;

type TitleCardProps = {
  title: CatalogTitle;
};

export function TitleCard({
  title: { title, kind, releaseYear, posterUrl, genres, ratings, availabilities },
}: TitleCardProps) {
  const details = [KIND_LABELS[kind], releaseYear].filter(Boolean).join(' · ');

  return (
    <article className={styles.card}>
      {posterUrl ? (
        <img
          className={styles.poster}
          src={posterUrl}
          alt={`Affiche de ${title}`}
          loading="lazy"
        />
      ) : (
        <PosterPlaceholder title={title} />
      )}
      <h2 className={styles.title}>{title}</h2>
      <p className={styles.details}>{details}</p>
      <TitleRatings
        kind={kind}
        ratings={ratings}
      />
      {genres.length > 0 && (
        <ul
          className={styles.genres}
          aria-label="Genres"
        >
          {genres.slice(0, MAX_GENRES).map(({ id, name }) => (
            <li
              key={id}
              className={styles.genre}
            >
              {name}
            </li>
          ))}
        </ul>
      )}
      <WhereToWatch availabilities={availabilities} />
    </article>
  );
}

// Plaid is about what is included in a subscription, free or with ads: those platforms get a logo.
// Rent and buy only get a mention, when there is nothing included.
function WhereToWatch({ availabilities }: { availabilities: TitleAvailability[] }) {
  const included = availabilities.filter((availability) => availability.included);
  const hidden = included.length - MAX_PLATFORMS;

  if (included.length === 0) {
    return availabilities.length > 0 ? <p className={styles.paidOnly}>Location ou achat</p> : null;
  }

  return (
    <ul
      className={styles.platforms}
      aria-label="Où regarder"
    >
      {included.slice(0, MAX_PLATFORMS).map(({ platform: { id, name, logoUrl } }) => (
        <li key={id}>
          {logoUrl ? (
            <img
              className={styles.platformLogo}
              src={logoUrl}
              alt={name}
              title={name}
              loading="lazy"
            />
          ) : (
            <span className={styles.platformName}>{name}</span>
          )}
        </li>
      ))}
      {hidden > 0 && (
        <li className={styles.morePlatforms}>
          <span aria-hidden="true">+{hidden}</span>
          <span className={styles.visuallyHidden}>
            et {hidden} {hidden > 1 ? 'autres plateformes' : 'autre plateforme'}
          </span>
        </li>
      )}
    </ul>
  );
}

function PosterPlaceholder({ title }: { title: string }) {
  return (
    <div
      className={styles.placeholder}
      role="img"
      aria-label={`Pas d'affiche pour ${title}`}
    >
      <svg
        width="40"
        height="40"
        viewBox="0 0 24 24"
        fill="none"
        stroke="currentColor"
        strokeWidth="1.5"
        strokeLinecap="round"
        strokeLinejoin="round"
        aria-hidden="true"
      >
        <rect
          x="3"
          y="4"
          width="18"
          height="16"
          rx="2"
        />
        <path d="M7 4v16M17 4v16M3 9h4M3 15h4M17 9h4M17 15h4" />
      </svg>
    </div>
  );
}
