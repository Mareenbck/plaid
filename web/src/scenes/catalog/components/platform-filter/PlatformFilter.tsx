import { useState } from 'react';

import type { FilterPlatform } from '@graphql/platforms/platforms.types';
import usePlatforms from '@graphql/platforms/usePlatforms';

import styles from './PlatformFilter.module.css';

type PlatformFilterProps = {
  // Slugs of the selected main platforms; empty for every platform.
  selected: string[];
  onChange: (platformSlugs: string[]) => void;
};

// Several platforms can be selected: the catalogue then shows the titles included on any of them.
// The well-known platforms come first; the others (Amazon channels, niche services) stay one click away.
export function PlatformFilter({ selected, onChange }: PlatformFilterProps) {
  const { platforms, loading, error } = usePlatforms();
  const [showOthers, setShowOthers] = useState(false);

  if (loading) {
    return null;
  }

  if (error) {
    return <p className={styles.error}>Le filtre par plateforme est indisponible pour le moment.</p>;
  }

  if (platforms.length === 0) {
    return null;
  }

  const others = platforms.filter((platform) => !platform.featured);
  // A selected platform stays visible, even among the others: the selection must never be hidden.
  const visible = showOthers
    ? platforms
    : platforms.filter((platform) => platform.featured || selected.includes(platform.slug));

  function toggle(slug: string) {
    onChange(selected.includes(slug) ? selected.filter((selectedSlug) => selectedSlug !== slug) : [...selected, slug]);
  }

  return (
    <div className={styles.filter}>
      <div
        role="group"
        aria-label="Plateformes"
        className={styles.group}
      >
        <button
          type="button"
          aria-pressed={selected.length === 0}
          className={styles.option}
          onClick={() => onChange([])}
        >
          Toutes les plateformes
        </button>
        {visible.map((platform) => (
          <PlatformOption
            key={platform.id}
            platform={platform}
            selected={selected.includes(platform.slug)}
            onToggle={toggle}
          />
        ))}
      </div>
      {others.length > 0 && (
        <button
          type="button"
          aria-expanded={showOthers}
          className={styles.more}
          onClick={() => setShowOthers(!showOthers)}
        >
          {showOthers ? 'Moins de plateformes' : `Autres plateformes (${others.length})`}
        </button>
      )}
    </div>
  );
}

type PlatformOptionProps = {
  platform: FilterPlatform;
  selected: boolean;
  onToggle: (slug: string) => void;
};

function PlatformOption({ platform: { slug, name, logoUrl }, selected, onToggle }: PlatformOptionProps) {
  return (
    <button
      type="button"
      aria-pressed={selected}
      className={styles.option}
      onClick={() => onToggle(slug)}
    >
      {logoUrl && (
        <img
          className={styles.logo}
          src={logoUrl}
          alt=""
          loading="lazy"
        />
      )}
      {name}
    </button>
  );
}
