import { render, screen, within } from '@testing-library/react';

import { buildPlatform, canalPlus, hboMax, netflix } from '@graphql/platforms/platforms.mocks';
import { buildAvailability, buildGenre, buildRating, buildTitle } from '@graphql/titles/titles.mocks';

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

  it('shows the ratings of the title', () => {
    render(<TitleCard title={buildTitle({ id: '1', title: 'Matrix', ratings: [buildRating('IMDB', 87)] })} />);

    const ratings = within(screen.getByRole('list', { name: 'Notes' })).getAllByRole('listitem');
    expect(ratings[0]).toHaveTextContent('IMDb 8,7');
    expect(ratings).toHaveLength(4);
  });

  it('leaves Rotten Tomatoes and Metacritic out of a series', () => {
    render(<TitleCard title={buildTitle({ id: '1', title: 'Friends', kind: 'SERIES' })} />);

    expect(within(screen.getByRole('list', { name: 'Notes' })).getAllByRole('listitem')).toHaveLength(2);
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

  describe('where to watch', () => {
    function whereToWatch() {
      return screen.getByRole('list', { name: 'Où regarder' });
    }

    it('shows the logo of each platform that includes the title, in the order given by the API', () => {
      const availabilities = [buildAvailability(netflix), buildAvailability(canalPlus, ['ADS'])];
      render(<TitleCard title={buildTitle({ id: '1', title: 'Friends', availabilities })} />);

      const logos = within(whereToWatch()).getAllByRole('img');
      expect(logos.map((logo) => logo.getAttribute('alt'))).toEqual(['Netflix', 'Canal+']);
      expect(logos[0]).toHaveAttribute('src', netflix.logoUrl);
    });

    it('shows the platforms offering the title for free too', () => {
      render(
        <TitleCard
          title={buildTitle({ id: '1', title: 'Arte', availabilities: [buildAvailability(hboMax, ['FREE'])] })}
        />,
      );

      expect(within(whereToWatch()).getByRole('img', { name: 'HBO Max' })).toBeInTheDocument();
    });

    it('shows the name of a platform without logo', () => {
      const availabilities = [
        buildAvailability(buildPlatform('99', 'plateforme-sans-logo', 'Plateforme sans logo', { logoUrl: null })),
      ];
      render(<TitleCard title={buildTitle({ id: '1', title: 'Dune', availabilities })} />);

      expect(within(whereToWatch()).getByText('Plateforme sans logo')).toBeInTheDocument();
    });

    it('shows at most 4 logos and says how many platforms are left', () => {
      const availabilities = ['1', '2', '3', '4', '5', '6'].map((id) =>
        buildAvailability(buildPlatform(id, `plateforme-${id}`, `Plateforme ${id}`)),
      );
      render(<TitleCard title={buildTitle({ id: '1', title: 'Dune', availabilities })} />);

      expect(within(whereToWatch()).getAllByRole('img')).toHaveLength(4);
      expect(screen.queryByRole('img', { name: 'Plateforme 5' })).not.toBeInTheDocument();
      expect(within(whereToWatch()).getByText('+2')).toBeInTheDocument();
      expect(within(whereToWatch()).getByText('et 2 autres plateformes')).toBeInTheDocument();
    });

    it('says "autre plateforme" in the singular when only one is left', () => {
      const availabilities = ['1', '2', '3', '4', '5'].map((id) =>
        buildAvailability(buildPlatform(id, `plateforme-${id}`, `Plateforme ${id}`)),
      );
      render(<TitleCard title={buildTitle({ id: '1', title: 'Dune', availabilities })} />);

      expect(within(whereToWatch()).getByText('et 1 autre plateforme')).toBeInTheDocument();
    });

    it('shows "Location ou achat" without any logo when the title can only be rented or bought', () => {
      const availabilities = [
        buildAvailability(buildPlatform('2', 'apple-tv-store', 'Apple TV Store'), ['RENT', 'BUY']),
      ];
      render(<TitleCard title={buildTitle({ id: '1', title: 'Dune', availabilities })} />);

      expect(screen.getByText('Location ou achat')).toBeInTheDocument();
      expect(screen.queryByRole('list', { name: 'Où regarder' })).not.toBeInTheDocument();
      expect(screen.queryByRole('img', { name: 'Apple TV Store' })).not.toBeInTheDocument();
    });

    it('shows only the included platforms when the title can also be rented or bought', () => {
      const availabilities = [
        buildAvailability(netflix),
        buildAvailability(buildPlatform('2', 'apple-tv-store', 'Apple TV Store'), ['RENT', 'BUY']),
      ];
      render(<TitleCard title={buildTitle({ id: '1', title: 'Dune', availabilities })} />);

      expect(
        within(whereToWatch())
          .getAllByRole('img')
          .map((logo) => logo.getAttribute('alt')),
      ).toEqual(['Netflix']);
      expect(screen.queryByText('Location ou achat')).not.toBeInTheDocument();
    });

    it('shows nothing about platforms when the title is on none', () => {
      render(<TitleCard title={buildTitle({ id: '1', title: 'Dune', availabilities: [] })} />);

      expect(screen.queryByRole('list', { name: 'Où regarder' })).not.toBeInTheDocument();
      expect(screen.queryByText('Location ou achat')).not.toBeInTheDocument();
    });
  });
});
