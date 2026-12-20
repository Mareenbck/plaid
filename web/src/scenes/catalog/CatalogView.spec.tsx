import { screen, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';

import {
  buildTitle,
  buildTitles,
  titlesGraphQLErrorMock,
  titlesMock,
  titlesNetworkErrorMock,
} from '@graphql/titles/titles.mocks';
import { CatalogView } from '@scenes/catalog/CatalogView';

import { renderWithProviders } from '../../testUtils';

const dune = buildTitle({ id: '1', title: 'Dune', kind: 'MOVIE', releaseYear: 2021 });
const friends = buildTitle({ id: '2', title: 'Friends', kind: 'SERIES', releaseYear: 1994 });
const matrix = buildTitle({ id: '3', title: 'Matrix', kind: 'MOVIE', releaseYear: 1999 });

const LOAD_ERROR = 'Impossible de charger le catalogue. Réessaie dans quelques instants.';

function cardTitles() {
  return screen.getAllByRole('heading', { level: 2 }).map((heading) => heading.textContent);
}

function filterButton(name: string) {
  return within(screen.getByRole('group', { name: 'Type de titre' })).getByRole('button', { name });
}

function currentUrl() {
  return screen.getByTestId('current-url').textContent;
}

describe('CatalogView', () => {
  let consoleErrorSpy: jest.SpyInstance;

  beforeEach(() => {
    consoleErrorSpy = jest.spyOn(console, 'error').mockImplementation(() => undefined);
  });

  afterEach(() => {
    consoleErrorSpy.mockRestore();
  });

  describe('while the catalogue is loading', () => {
    it('shows a loading message', () => {
      renderWithProviders(<CatalogView />, { mocks: [titlesMock({ titles: [dune] })] });

      expect(screen.getByRole('status')).toHaveTextContent('Chargement du catalogue…');
    });
  });

  describe('when the catalogue has titles', () => {
    it('shows every title in the order returned by the API, most popular first', async () => {
      renderWithProviders(<CatalogView />, { mocks: [titlesMock({ titles: [dune, friends, matrix] })] });

      expect(await screen.findByRole('heading', { name: 'Dune' })).toBeInTheDocument();
      expect(cardTitles()).toEqual(['Dune', 'Friends', 'Matrix']);
    });

    it('shows the kind and the year of each title', async () => {
      renderWithProviders(<CatalogView />, { mocks: [titlesMock({ titles: [dune, friends] })] });

      expect(await screen.findByText('Film · 2021')).toBeInTheDocument();
      expect(screen.getByText('Série · 1994')).toBeInTheDocument();
    });

    it('shows the posters with a text alternative', async () => {
      renderWithProviders(<CatalogView />, { mocks: [titlesMock({ titles: [dune] })] });

      expect(await screen.findByRole('img', { name: 'Affiche de Dune' })).toHaveAttribute(
        'src',
        'https://image.tmdb.org/t/p/w342/1.jpg',
      );
    });

    it('shows "Tous" as the selected filter by default', async () => {
      renderWithProviders(<CatalogView />, { mocks: [titlesMock({ titles: [dune] })] });

      await screen.findByRole('heading', { name: 'Dune' });

      expect(filterButton('Tous')).toHaveAttribute('aria-pressed', 'true');
      expect(filterButton('Films')).toHaveAttribute('aria-pressed', 'false');
      expect(filterButton('Séries')).toHaveAttribute('aria-pressed', 'false');
    });
  });

  describe('filter by kind', () => {
    it('shows only series after a click on "Séries", and keeps the filter in the URL', async () => {
      const user = userEvent.setup();
      renderWithProviders(<CatalogView />, {
        mocks: [titlesMock({ titles: [dune, friends] }), titlesMock({ kind: 'SERIES', titles: [friends] })],
      });
      await screen.findByRole('heading', { name: 'Dune' });

      await user.click(filterButton('Séries'));

      expect(await screen.findByRole('heading', { name: 'Friends' })).toBeInTheDocument();
      expect(cardTitles()).toEqual(['Friends']);
      expect(filterButton('Séries')).toHaveAttribute('aria-pressed', 'true');
      expect(currentUrl()).toBe('/?type=series');
    });

    it('shows only films after a click on "Films"', async () => {
      const user = userEvent.setup();
      renderWithProviders(<CatalogView />, {
        mocks: [titlesMock({ titles: [dune, friends] }), titlesMock({ kind: 'MOVIE', titles: [dune] })],
      });
      await screen.findByRole('heading', { name: 'Friends' });

      await user.click(filterButton('Films'));

      expect(await screen.findByText('Film · 2021')).toBeInTheDocument();
      expect(screen.queryByRole('heading', { name: 'Friends' })).not.toBeInTheDocument();
      expect(currentUrl()).toBe('/?type=movie');
    });

    it('applies the filter from the URL on load, as after a page reload', async () => {
      renderWithProviders(<CatalogView />, {
        route: '/?type=series',
        mocks: [titlesMock({ kind: 'SERIES', titles: [friends] })],
      });

      expect(await screen.findByRole('heading', { name: 'Friends' })).toBeInTheDocument();
      expect(filterButton('Séries')).toHaveAttribute('aria-pressed', 'true');
    });

    it('removes the filter from the URL after a click on "Tous"', async () => {
      const user = userEvent.setup();
      renderWithProviders(<CatalogView />, {
        route: '/?type=series',
        mocks: [titlesMock({ kind: 'SERIES', titles: [friends] }), titlesMock({ titles: [dune, friends] })],
      });
      await screen.findByRole('heading', { name: 'Friends' });

      await user.click(filterButton('Tous'));

      expect(await screen.findByRole('heading', { name: 'Dune' })).toBeInTheDocument();
      expect(currentUrl()).toBe('/');
    });

    it.each(['documentary', 'constructor', 'toString'])(
      'ignores the unknown type "%s" in the URL and shows every title',
      async (urlValue) => {
        renderWithProviders(<CatalogView />, {
          route: `/?type=${urlValue}`,
          mocks: [titlesMock({ titles: [dune, friends] })],
        });

        expect(await screen.findByRole('heading', { name: 'Friends' })).toBeInTheDocument();
        expect(filterButton('Tous')).toHaveAttribute('aria-pressed', 'true');
      },
    );
  });

  describe('pagination', () => {
    const firstPage = buildTitles(20);
    const secondPage = buildTitles(2, 21);

    it('adds the next titles after a click on "Voir plus", without duplicates', async () => {
      const user = userEvent.setup();
      renderWithProviders(<CatalogView />, {
        mocks: [
          titlesMock({ titles: firstPage, hasNextPage: true }),
          titlesMock({ after: 'cursor-20', titles: secondPage }),
        ],
      });
      await screen.findByRole('heading', { name: 'Titre 1' });

      await user.click(screen.getByRole('button', { name: 'Voir plus' }));

      expect(await screen.findByRole('heading', { name: 'Titre 22' })).toBeInTheDocument();
      expect(cardTitles()).toEqual(Array.from({ length: 22 }, (_, index) => `Titre ${index + 1}`));
    });

    it('hides "Voir plus" once the last page is shown', async () => {
      const user = userEvent.setup();
      renderWithProviders(<CatalogView />, {
        mocks: [
          titlesMock({ titles: firstPage, hasNextPage: true }),
          titlesMock({ after: 'cursor-20', titles: secondPage }),
        ],
      });
      await user.click(await screen.findByRole('button', { name: 'Voir plus' }));

      await screen.findByRole('heading', { name: 'Titre 22' });

      expect(screen.queryByRole('button', { name: 'Voir plus' })).not.toBeInTheDocument();
    });

    it('does not show "Voir plus" when every title fits on one page', async () => {
      renderWithProviders(<CatalogView />, { mocks: [titlesMock({ titles: [dune, friends] })] });

      await screen.findByRole('heading', { name: 'Dune' });

      expect(screen.queryByRole('button', { name: 'Voir plus' })).not.toBeInTheDocument();
    });

    it('keeps the titles already shown and explains the problem when the next page fails', async () => {
      const user = userEvent.setup();
      renderWithProviders(<CatalogView />, {
        mocks: [titlesMock({ titles: firstPage, hasNextPage: true }), titlesNetworkErrorMock({ after: 'cursor-20' })],
      });

      await user.click(await screen.findByRole('button', { name: 'Voir plus' }));

      expect(await screen.findByRole('alert')).toHaveTextContent(
        'Impossible de charger la suite du catalogue. Réessaie.',
      );
      expect(cardTitles()).toHaveLength(20);
      expect(screen.getByRole('button', { name: 'Voir plus' })).toBeEnabled();
    });

    it('clears the "Voir plus" error after switching to another filter', async () => {
      const user = userEvent.setup();
      renderWithProviders(<CatalogView />, {
        mocks: [
          titlesMock({ titles: firstPage, hasNextPage: true }),
          titlesNetworkErrorMock({ after: 'cursor-20' }),
          titlesMock({ kind: 'SERIES', titles: [friends] }),
        ],
      });
      await user.click(await screen.findByRole('button', { name: 'Voir plus' }));
      await screen.findByRole('alert');

      await user.click(filterButton('Séries'));

      expect(await screen.findByRole('heading', { name: 'Friends' })).toBeInTheDocument();
      expect(screen.queryByRole('alert')).not.toBeInTheDocument();
    });
  });

  describe('when the catalogue is empty', () => {
    it('says so', async () => {
      renderWithProviders(<CatalogView />, { mocks: [titlesMock({ titles: [] })] });

      expect(await screen.findByText('Le catalogue est vide.')).toBeInTheDocument();
      expect(screen.queryByRole('button', { name: 'Voir plus' })).not.toBeInTheDocument();
    });

    it('says there is no series when the "Séries" filter finds nothing', async () => {
      renderWithProviders(<CatalogView />, {
        route: '/?type=series',
        mocks: [titlesMock({ kind: 'SERIES', titles: [] })],
      });

      expect(await screen.findByText('Aucune série dans le catalogue.')).toBeInTheDocument();
    });

    it('says there is no film when the "Films" filter finds nothing', async () => {
      renderWithProviders(<CatalogView />, {
        route: '/?type=movie',
        mocks: [titlesMock({ kind: 'MOVIE', titles: [] })],
      });

      expect(await screen.findByText('Aucun film dans le catalogue.')).toBeInTheDocument();
    });
  });

  describe('when the API fails', () => {
    it('shows an error message in French on a network error', async () => {
      renderWithProviders(<CatalogView />, { mocks: [titlesNetworkErrorMock()] });

      expect(await screen.findByRole('alert')).toHaveTextContent(LOAD_ERROR);
    });

    it('shows the same message when the API returns a GraphQL error', async () => {
      renderWithProviders(<CatalogView />, { mocks: [titlesGraphQLErrorMock()] });

      expect(await screen.findByRole('alert')).toHaveTextContent(LOAD_ERROR);
    });

    it('does not show the technical error to the user, but logs it for debugging', async () => {
      renderWithProviders(<CatalogView />, { mocks: [titlesNetworkErrorMock()] });

      await screen.findByRole('alert');

      expect(screen.queryByText(/Failed to fetch/)).not.toBeInTheDocument();
      expect(consoleErrorSpy).toHaveBeenCalledWith('Titles query failed', expect.any(Error));
    });
  });
});
