import { screen } from '@testing-library/react';

import { titlesMock } from '@graphql/titles/titles.mocks';

import { App } from './App';
import { renderWithProviders } from './testUtils';

describe('App', () => {
  it('shows the catalogue on the home page, with the TMDB notice', async () => {
    renderWithProviders(<App />, { mocks: [titlesMock({ titles: [] })] });

    expect(screen.getByRole('heading', { level: 1, name: 'Catalogue' })).toBeInTheDocument();
    expect(screen.getByText(/uses the TMDB API/)).toBeInTheDocument();
    expect(await screen.findByText('Le catalogue est vide.')).toBeInTheDocument();
  });

  it('sends an unknown address back to the catalogue', async () => {
    renderWithProviders(<App />, { route: '/films/42', mocks: [titlesMock({ titles: [] })] });

    expect(screen.getByRole('heading', { level: 1, name: 'Catalogue' })).toBeInTheDocument();
    expect(screen.getByTestId('current-url')).toHaveTextContent(/^\/$/);
    await screen.findByText('Le catalogue est vide.');
  });
});
