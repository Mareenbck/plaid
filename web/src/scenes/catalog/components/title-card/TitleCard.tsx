import type { CatalogTitle } from '@graphql/titles/titles.types';

import { KIND_LABELS } from '../../catalog.constants';
import styles from './TitleCard.module.css';

// More would not fit on a card: the first genres are the main ones (TMDB order).
const MAX_GENRES = 3;

type TitleCardProps = {
  title: CatalogTitle;
};

export function TitleCard({ title: { title, kind, releaseYear, posterUrl, genres } }: TitleCardProps) {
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
    </article>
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
