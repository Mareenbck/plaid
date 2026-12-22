import { Link, Outlet } from 'react-router';

import styles from './Layout.module.css';

export function Layout() {
  return (
    <div className={styles.page}>
      <header className={styles.header}>
        <Link
          to="/"
          className={styles.logo}
        >
          Plaid
        </Link>
      </header>
      <main className={styles.main}>
        <Outlet />
      </main>
      <footer className={styles.footer}>
        <img
          src="/tmdb-logo.svg"
          alt="TMDB"
          className={styles.tmdbLogo}
        />
        <p>This product uses the TMDB API but is not endorsed or certified by TMDB.</p>
        <p>
          Plateformes de diffusion fournies par{' '}
          <a
            href="https://www.justwatch.com/fr"
            className={styles.creditLink}
          >
            JustWatch
          </a>
          .
        </p>
      </footer>
    </div>
  );
}
