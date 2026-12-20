import { render, screen } from '@testing-library/react';

import { buildTitle } from '@graphql/titles/titles.mocks';

import { TitleCard } from './TitleCard';

describe('TitleCard', () => {
  it('shows the title, its kind and its year', () => {
    render(<TitleCard title={buildTitle({ id: '1', title: 'Friends', kind: 'SERIES', releaseYear: 1994 })} />);

    expect(screen.getByRole('heading', { name: 'Friends' })).toBeInTheDocument();
    expect(screen.getByText('Série · 1994')).toBeInTheDocument();
  });

  it('shows only the kind when the year is unknown', () => {
    render(<TitleCard title={buildTitle({ id: '1', title: 'Inédit', kind: 'MOVIE', releaseYear: null })} />);

    expect(screen.getByText('Film')).toBeInTheDocument();
  });

  it('shows the poster with a text alternative', () => {
    render(
      <TitleCard
        title={buildTitle({ id: '1', title: 'Dune', posterUrl: 'https://image.tmdb.org/t/p/w342/dune.jpg' })}
      />,
    );

    expect(screen.getByRole('img', { name: 'Affiche de Dune' })).toHaveAttribute(
      'src',
      'https://image.tmdb.org/t/p/w342/dune.jpg',
    );
  });

  it('shows a placeholder with a text alternative when there is no poster', () => {
    render(<TitleCard title={buildTitle({ id: '1', title: 'Inédit', posterUrl: null })} />);

    expect(screen.getByRole('img', { name: "Pas d'affiche pour Inédit" })).toBeInTheDocument();
    expect(screen.queryByRole('img', { name: 'Affiche de Inédit' })).not.toBeInTheDocument();
  });
});
