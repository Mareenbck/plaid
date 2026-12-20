import type { TitleKind } from '@graphql/generated';

import styles from './KindFilter.module.css';

type KindFilterOption = {
  kind: TitleKind | undefined;
  label: string;
};

const OPTIONS: KindFilterOption[] = [
  { kind: undefined, label: 'Tous' },
  { kind: 'MOVIE', label: 'Films' },
  { kind: 'SERIES', label: 'Séries' },
];

type KindFilterProps = {
  selected: TitleKind | undefined;
  onChange: (kind: TitleKind | undefined) => void;
};

export function KindFilter({ selected, onChange }: KindFilterProps) {
  return (
    <div
      role="group"
      aria-label="Type de titre"
      className={styles.group}
    >
      {OPTIONS.map(({ kind, label }) => (
        <button
          key={label}
          type="button"
          aria-pressed={selected === kind}
          className={styles.option}
          onClick={() => onChange(kind)}
        >
          {label}
        </button>
      ))}
    </div>
  );
}
