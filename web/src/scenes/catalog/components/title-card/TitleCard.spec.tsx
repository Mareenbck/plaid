import { render, screen, within } from '@testing-library/react';

import { buildGenre, buildTitle } from '@graphql/titles/titles.mocks';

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

  describe('genres', () => {
    it('shows the genres in the order given by the API', () => {
      const genres = [buildGenre('35', 'Comédie'), buildGenre('18', 'Drame')];
      render(<TitleCard title={buildTitle({ id: '1', title: 'Friends', genres })} />);

      const items = within(screen.getByRole('list', { name: 'Genres' })).getAllByRole('listitem');
      expect(items.map((item) => item.textContent)).toEqual(['Comédie', 'Drame']);
    });

    it('shows at most the first 3 genres', () => {
      const genres = [
        buildGenre('28', 'Action'),
        buildGenre('12', 'Aventure'),
        buildGenre('878', 'Science-Fiction'),
        buildGenre('53', 'Thriller'),
      ];
      render(<TitleCard title={buildTitle({ id: '1', title: 'Dune', genres })} />);

      expect(within(screen.getByRole('list', { name: 'Genres' })).getAllByRole('listitem')).toHaveLength(3);
      expect(screen.queryByText('Thriller')).not.toBeInTheDocument();
    });

    it('shows no genre list when the title has none', () => {
      render(<TitleCard title={buildTitle({ id: '1', title: 'Inédit', genres: [] })} />);

      expect(screen.queryByRole('list', { name: 'Genres' })).not.toBeInTheDocument();
    });
  });
});
