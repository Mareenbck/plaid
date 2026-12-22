import { screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';

import type { MockLink } from '@apollo/client/testing';

import { buildPlatform, netflix, platformsErrorMock, platformsMock } from '@graphql/platforms/platforms.mocks';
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

type RenderCatalogOptions = {
  mocks: MockLink.MockedResponse[];
  route?: string;
  // The platform filter always asks for the platforms: answered with Netflix, Canal+ and HBO Max by default.
  platforms?: MockLink.MockedResponse;
};

function renderCatalog({ mocks, route, platforms = platformsMock() }: RenderCatalogOptions) {
  return renderWithProviders(<CatalogView />, { route, mocks: [platforms, ...mocks] });
}

function cardTitles() {
  return screen.getAllByRole('heading', { level: 2 }).map((heading) => heading.textContent);
}

function filterButton(name: string) {
  return within(screen.getByRole('group', { name: 'Type de titre' })).getByRole('button', { name });
}

function platformButton(name: string) {
  return within(screen.getByRole('group', { name: 'Plateformes' })).getByRole('button', { name });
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
      renderCatalog({ mocks: [titlesMock({ titles: [dune] })] });

      expect(screen.getByRole('status')).toHaveTextContent('Chargement du catalogue…');
    });
  });

  describe('when the catalogue has titles', () => {
    it('shows every title in the order returned by the API, most popular first', async () => {
      renderCatalog({ mocks: [titlesMock({ titles: [dune, friends, matrix] })] });

      expect(await screen.findByRole('heading', { name: 'Dune' })).toBeInTheDocument();
      expect(cardTitles()).toEqual(['Dune', 'Friends', 'Matrix']);
    });

    it('shows the kind and the year of each title', async () => {
      renderCatalog({ mocks: [titlesMock({ titles: [dune, friends] })] });

      expect(await screen.findByText('Film · 2021')).toBeInTheDocument();
      expect(screen.getByText('Série · 1994')).toBeInTheDocument();
    });

    it('shows the posters with a text alternative', async () => {
      renderCatalog({ mocks: [titlesMock({ titles: [dune] })] });

      expect(await screen.findByRole('img', { name: 'Affiche de Dune' })).toHaveAttribute(
        'src',
        'https://image.tmdb.org/t/p/w342/1.jpg',
      );
    });

    it('shows "Tous" as the selected filter by default', async () => {
      renderCatalog({ mocks: [titlesMock({ titles: [dune] })] });

      await screen.findByRole('heading', { name: 'Dune' });

      expect(filterButton('Tous')).toHaveAttribute('aria-pressed', 'true');
      expect(filterButton('Films')).toHaveAttribute('aria-pressed', 'false');
      expect(filterButton('Séries')).toHaveAttribute('aria-pressed', 'false');
    });
  });

  describe('filter by kind', () => {
    it('shows only series after a click on "Séries", and keeps the filter in the URL', async () => {
      const user = userEvent.setup();
      renderCatalog({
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
      renderCatalog({
        mocks: [titlesMock({ titles: [dune, friends] }), titlesMock({ kind: 'MOVIE', titles: [dune] })],
      });
      await screen.findByRole('heading', { name: 'Friends' });

      await user.click(filterButton('Films'));

      expect(await screen.findByText('Film · 2021')).toBeInTheDocument();
      expect(screen.queryByRole('heading', { name: 'Friends' })).not.toBeInTheDocument();
      expect(currentUrl()).toBe('/?type=movie');
    });

    it('applies the filter from the URL on load, as after a page reload', async () => {
      renderCatalog({
        route: '/?type=series',
        mocks: [titlesMock({ kind: 'SERIES', titles: [friends] })],
      });

      expect(await screen.findByRole('heading', { name: 'Friends' })).toBeInTheDocument();
      expect(filterButton('Séries')).toHaveAttribute('aria-pressed', 'true');
    });

    it('removes the filter from the URL after a click on "Tous"', async () => {
      const user = userEvent.setup();
      renderCatalog({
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
        renderCatalog({
          route: `/?type=${urlValue}`,
          mocks: [titlesMock({ titles: [dune, friends] })],
        });

        expect(await screen.findByRole('heading', { name: 'Friends' })).toBeInTheDocument();
        expect(filterButton('Tous')).toHaveAttribute('aria-pressed', 'true');
      },
    );
  });

  describe('filter by platform', () => {
    it('offers the platforms from the API, with "Toutes les plateformes" selected by default', async () => {
      renderCatalog({ mocks: [titlesMock({ titles: [dune] })] });

      const group = await screen.findByRole('group', { name: 'Plateformes' });

      expect(
        within(group)
          .getAllByRole('button')
          .map((button) => button.textContent),
      ).toEqual(['Toutes les plateformes', 'Netflix', 'Canal+', 'HBO Max']);
      expect(platformButton('Toutes les plateformes')).toHaveAttribute('aria-pressed', 'true');
      expect(platformButton('Netflix')).toHaveAttribute('aria-pressed', 'false');
    });

    it('shows only the titles on Canal+ after a click on "Canal+", and keeps the filter in the URL', async () => {
      const user = userEvent.setup();
      renderCatalog({
        mocks: [titlesMock({ titles: [dune, friends] }), titlesMock({ platformSlugs: ['canal-plus'], titles: [dune] })],
      });
      await screen.findByRole('heading', { name: 'Friends' });

      await user.click(await screen.findByRole('button', { name: 'Canal+' }));

      expect(await screen.findByRole('heading', { name: 'Dune' })).toBeInTheDocument();
      expect(cardTitles()).toEqual(['Dune']);
      expect(platformButton('Canal+')).toHaveAttribute('aria-pressed', 'true');
      expect(platformButton('Toutes les plateformes')).toHaveAttribute('aria-pressed', 'false');
      expect(currentUrl()).toBe('/?platform=canal-plus');
    });

    it('adds a second platform to the selection and shows the titles of both', async () => {
      const user = userEvent.setup();
      renderCatalog({
        route: '/?platform=canal-plus',
        mocks: [
          titlesMock({ platformSlugs: ['canal-plus'], titles: [dune] }),
          titlesMock({ platformSlugs: ['canal-plus', 'netflix'], titles: [dune, friends] }),
        ],
      });
      await screen.findByRole('heading', { name: 'Dune' });

      await user.click(await screen.findByRole('button', { name: 'Netflix' }));

      expect(await screen.findByRole('heading', { name: 'Friends' })).toBeInTheDocument();
      expect(platformButton('Canal+')).toHaveAttribute('aria-pressed', 'true');
      expect(platformButton('Netflix')).toHaveAttribute('aria-pressed', 'true');
      expect(currentUrl()).toBe('/?platform=canal-plus&platform=netflix');
    });

    it('removes a platform from the selection after a second click', async () => {
      const user = userEvent.setup();
      renderCatalog({
        route: '/?platform=canal-plus&platform=netflix',
        mocks: [
          titlesMock({ platformSlugs: ['canal-plus', 'netflix'], titles: [dune, friends] }),
          titlesMock({ platformSlugs: ['netflix'], titles: [friends] }),
        ],
      });
      await screen.findByRole('heading', { name: 'Dune' });

      await user.click(await screen.findByRole('button', { name: 'Canal+' }));

      expect(await screen.findByRole('heading', { name: 'Friends' })).toBeInTheDocument();
      expect(cardTitles()).toEqual(['Friends']);
      expect(platformButton('Canal+')).toHaveAttribute('aria-pressed', 'false');
      expect(currentUrl()).toBe('/?platform=netflix');
    });

    it('shows every title again after a click on "Toutes les plateformes"', async () => {
      const user = userEvent.setup();
      renderCatalog({
        route: '/?platform=canal-plus',
        mocks: [titlesMock({ platformSlugs: ['canal-plus'], titles: [dune] }), titlesMock({ titles: [dune, friends] })],
      });
      await screen.findByRole('heading', { name: 'Dune' });

      await user.click(await screen.findByRole('button', { name: 'Toutes les plateformes' }));

      expect(await screen.findByRole('heading', { name: 'Friends' })).toBeInTheDocument();
      expect(currentUrl()).toBe('/');
    });

    it('applies the platforms from the URL on load, as after a page reload', async () => {
      renderCatalog({
        route: '/?platform=netflix',
        mocks: [titlesMock({ platformSlugs: ['netflix'], titles: [friends] })],
      });

      expect(await screen.findByRole('heading', { name: 'Friends' })).toBeInTheDocument();
      expect(await screen.findByRole('button', { name: 'Netflix' })).toHaveAttribute('aria-pressed', 'true');
    });

    it('ignores the values that are not platform slugs in the URL, and the repeated ones', async () => {
      renderCatalog({
        route: '/?platform=Netflix&platform=netflix&platform=netflix&platform=..%2Fadmin&platform=canal--plus',
        mocks: [titlesMock({ platformSlugs: ['netflix'], titles: [friends] })],
      });

      expect(await screen.findByRole('heading', { name: 'Friends' })).toBeInTheDocument();
      await waitFor(() => expect(currentUrl()).toBe('/?platform=netflix'));
    });

    describe('platform in the URL that the filter does not offer', () => {
      it('drops it from the URL and keeps the known ones selected', async () => {
        renderCatalog({
          route: '/?platform=netflix&platform=old-platform',
          mocks: [
            titlesMock({ platformSlugs: ['netflix', 'old-platform'], titles: [friends] }),
            titlesMock({ platformSlugs: ['netflix'], titles: [friends] }),
          ],
        });

        await waitFor(() => expect(currentUrl()).toBe('/?platform=netflix'));
        expect(await screen.findByRole('heading', { name: 'Friends' })).toBeInTheDocument();
        expect(await screen.findByRole('button', { name: 'Netflix' })).toHaveAttribute('aria-pressed', 'true');
      });

      it('shows every platform again, keeping the kind, when no platform of the URL is known', async () => {
        renderCatalog({
          route: '/?type=series&platform=old-platform',
          mocks: [
            titlesMock({ kind: 'SERIES', platformSlugs: ['old-platform'], titles: [] }),
            titlesMock({ kind: 'SERIES', titles: [friends] }),
          ],
        });

        await waitFor(() => expect(currentUrl()).toBe('/?type=series'));
        expect(await screen.findByRole('heading', { name: 'Friends' })).toBeInTheDocument();
        expect(await screen.findByRole('button', { name: 'Toutes les plateformes' })).toHaveAttribute(
          'aria-pressed',
          'true',
        );
        expect(filterButton('Séries')).toHaveAttribute('aria-pressed', 'true');
      });

      it('keeps the URL as it is when the platforms cannot be loaded', async () => {
        renderCatalog({
          route: '/?platform=old-platform',
          mocks: [titlesMock({ platformSlugs: ['old-platform'], titles: [] })],
          platforms: platformsErrorMock(),
        });

        expect(
          await screen.findByText('Le filtre par plateforme est indisponible pour le moment.'),
        ).toBeInTheDocument();
        expect(await screen.findByText('Aucun titre sur les plateformes choisies.')).toBeInTheDocument();
        expect(currentUrl()).toBe('/?platform=old-platform');
      });
    });

    it('keeps the kind filter when a platform is chosen', async () => {
      const user = userEvent.setup();
      renderCatalog({
        route: '/?type=movie',
        mocks: [
          titlesMock({ kind: 'MOVIE', titles: [dune, matrix] }),
          titlesMock({ kind: 'MOVIE', platformSlugs: ['canal-plus'], titles: [dune] }),
        ],
      });
      await screen.findByRole('heading', { name: 'Matrix' });

      await user.click(await screen.findByRole('button', { name: 'Canal+' }));

      expect(await screen.findByRole('heading', { name: 'Dune' })).toBeInTheDocument();
      expect(cardTitles()).toEqual(['Dune']);
      expect(filterButton('Films')).toHaveAttribute('aria-pressed', 'true');
      expect(currentUrl()).toBe('/?type=movie&platform=canal-plus');
    });

    it('keeps the platforms when the kind changes', async () => {
      const user = userEvent.setup();
      renderCatalog({
        route: '/?platform=netflix',
        mocks: [
          titlesMock({ platformSlugs: ['netflix'], titles: [friends] }),
          titlesMock({ kind: 'SERIES', platformSlugs: ['netflix'], titles: [friends] }),
        ],
      });
      await screen.findByRole('heading', { name: 'Friends' });

      await user.click(filterButton('Séries'));

      expect(await screen.findByRole('heading', { name: 'Friends' })).toBeInTheDocument();
      expect(currentUrl()).toBe('/?type=series&platform=netflix');
    });

    describe('other platforms', () => {
      function otherPlatformsButton() {
        return screen.getByRole('button', { name: /plateformes \(|Moins de plateformes/ });
      }

      it('shows the well-known platforms first and hides the others behind a button', async () => {
        renderCatalog({ mocks: [titlesMock({ titles: [dune] })] });

        await screen.findByRole('group', { name: 'Plateformes' });

        expect(screen.queryByRole('button', { name: 'Shahid VIP' })).not.toBeInTheDocument();
        expect(screen.queryByRole('button', { name: 'Hayu' })).not.toBeInTheDocument();
        expect(otherPlatformsButton()).toHaveTextContent('Autres plateformes (2)');
        expect(otherPlatformsButton()).toHaveAttribute('aria-expanded', 'false');
      });

      it('shows every platform, in the API order, after a click on "Autres plateformes"', async () => {
        const user = userEvent.setup();
        renderCatalog({ mocks: [titlesMock({ titles: [dune] })] });
        await screen.findByRole('group', { name: 'Plateformes' });

        await user.click(otherPlatformsButton());

        const group = screen.getByRole('group', { name: 'Plateformes' });
        expect(
          within(group)
            .getAllByRole('button')
            .map((button) => button.textContent),
        ).toEqual(['Toutes les plateformes', 'Netflix', 'Canal+', 'Shahid VIP', 'HBO Max', 'Hayu']);
        expect(otherPlatformsButton()).toHaveTextContent('Moins de plateformes');
        expect(otherPlatformsButton()).toHaveAttribute('aria-expanded', 'true');
      });

      it('hides the other platforms again after a click on "Moins de plateformes"', async () => {
        const user = userEvent.setup();
        renderCatalog({ mocks: [titlesMock({ titles: [dune] })] });
        await screen.findByRole('group', { name: 'Plateformes' });

        await user.click(otherPlatformsButton());
        await user.click(otherPlatformsButton());

        expect(screen.queryByRole('button', { name: 'Hayu' })).not.toBeInTheDocument();
        expect(otherPlatformsButton()).toHaveTextContent('Autres plateformes (2)');
      });

      it('filters on another platform once shown', async () => {
        const user = userEvent.setup();
        renderCatalog({
          mocks: [titlesMock({ titles: [dune, friends] }), titlesMock({ platformSlugs: ['hayu'], titles: [friends] })],
        });
        await screen.findByRole('heading', { name: 'Dune' });

        await user.click(await screen.findByRole('button', { name: 'Autres plateformes (2)' }));
        await user.click(screen.getByRole('button', { name: 'Hayu' }));

        expect(await screen.findByRole('heading', { name: 'Friends' })).toBeInTheDocument();
        expect(cardTitles()).toEqual(['Friends']);
        expect(currentUrl()).toBe('/?platform=hayu');
      });

      it('keeps a selected platform visible even when the other platforms are hidden', async () => {
        renderCatalog({
          route: '/?platform=hayu',
          mocks: [titlesMock({ platformSlugs: ['hayu'], titles: [friends] })],
        });

        expect(await screen.findByRole('button', { name: 'Hayu' })).toHaveAttribute('aria-pressed', 'true');
        expect(screen.queryByRole('button', { name: 'Shahid VIP' })).not.toBeInTheDocument();
        expect(otherPlatformsButton()).toHaveTextContent('Autres plateformes (2)');
      });

      it('shows no "Autres plateformes" button when every platform is a well-known one', async () => {
        renderCatalog({ mocks: [titlesMock({ titles: [dune] })], platforms: platformsMock([netflix]) });

        await screen.findByRole('group', { name: 'Plateformes' });

        expect(screen.queryByRole('button', { name: /Autres plateformes/ })).not.toBeInTheDocument();
      });
    });

    it('says when no title is on the chosen platforms', async () => {
      renderCatalog({ route: '/?platform=netflix', mocks: [titlesMock({ platformSlugs: ['netflix'], titles: [] })] });

      expect(await screen.findByText('Aucun titre sur les plateformes choisies.')).toBeInTheDocument();
    });

    it('says when no series is on the chosen platforms', async () => {
      renderCatalog({
        route: '/?type=series&platform=netflix',
        mocks: [titlesMock({ kind: 'SERIES', platformSlugs: ['netflix'], titles: [] })],
      });

      expect(await screen.findByText('Aucune série sur les plateformes choisies.')).toBeInTheDocument();
    });

    it('shows the logo of each platform next to its name', async () => {
      renderCatalog({
        mocks: [titlesMock({ titles: [] })],
        platforms: platformsMock([netflix, buildPlatform('99', 'sans-logo', 'Sans logo', { logoUrl: null })]),
      });

      const netflixButton = await screen.findByRole('button', { name: 'Netflix' });

      expect(within(netflixButton).getByRole('presentation')).toHaveAttribute('src', netflix.logoUrl);
      expect(screen.getByRole('button', { name: 'Sans logo' })).toBeInTheDocument();
    });

    it('explains that the filter is unavailable when the platforms cannot be loaded, and still shows the catalogue', async () => {
      renderCatalog({ mocks: [titlesMock({ titles: [dune] })], platforms: platformsErrorMock() });

      expect(await screen.findByText('Le filtre par plateforme est indisponible pour le moment.')).toBeInTheDocument();
      expect(await screen.findByRole('heading', { name: 'Dune' })).toBeInTheDocument();
      expect(screen.queryByRole('group', { name: 'Plateformes' })).not.toBeInTheDocument();
    });

    it('shows no platform filter when no platform has titles', async () => {
      renderCatalog({ mocks: [titlesMock({ titles: [dune] })], platforms: platformsMock([]) });

      await screen.findByRole('heading', { name: 'Dune' });

      expect(screen.queryByRole('group', { name: 'Plateformes' })).not.toBeInTheDocument();
    });
  });

  describe('pagination', () => {
    const firstPage = buildTitles(20);
    const secondPage = buildTitles(2, 21);

    it('adds the next titles after a click on "Voir plus", without duplicates', async () => {
      const user = userEvent.setup();
      renderCatalog({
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
      renderCatalog({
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
      renderCatalog({ mocks: [titlesMock({ titles: [dune, friends] })] });

      await screen.findByRole('heading', { name: 'Dune' });

      expect(screen.queryByRole('button', { name: 'Voir plus' })).not.toBeInTheDocument();
    });

    it('keeps the titles already shown and explains the problem when the next page fails', async () => {
      const user = userEvent.setup();
      renderCatalog({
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
      renderCatalog({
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
      renderCatalog({ mocks: [titlesMock({ titles: [] })] });

      expect(await screen.findByText('Le catalogue est vide.')).toBeInTheDocument();
      expect(screen.queryByRole('button', { name: 'Voir plus' })).not.toBeInTheDocument();
    });

    it('says there is no series when the "Séries" filter finds nothing', async () => {
      renderCatalog({
        route: '/?type=series',
        mocks: [titlesMock({ kind: 'SERIES', titles: [] })],
      });

      expect(await screen.findByText('Aucune série dans le catalogue.')).toBeInTheDocument();
    });

    it('says there is no film when the "Films" filter finds nothing', async () => {
      renderCatalog({
        route: '/?type=movie',
        mocks: [titlesMock({ kind: 'MOVIE', titles: [] })],
      });

      expect(await screen.findByText('Aucun film dans le catalogue.')).toBeInTheDocument();
    });
  });

  describe('when the API fails', () => {
    it('shows an error message in French on a network error', async () => {
      renderCatalog({ mocks: [titlesNetworkErrorMock()] });

      expect(await screen.findByRole('alert')).toHaveTextContent(LOAD_ERROR);
    });

    it('shows the same message when the API returns a GraphQL error', async () => {
      renderCatalog({ mocks: [titlesGraphQLErrorMock()] });

      expect(await screen.findByRole('alert')).toHaveTextContent(LOAD_ERROR);
    });

    it('does not show the technical error to the user, but logs it for debugging', async () => {
      renderCatalog({ mocks: [titlesNetworkErrorMock()] });

      await screen.findByRole('alert');

      expect(screen.queryByText(/Failed to fetch/)).not.toBeInTheDocument();
      expect(consoleErrorSpy).toHaveBeenCalledWith('Titles query failed', expect.any(Error));
    });
  });
});
