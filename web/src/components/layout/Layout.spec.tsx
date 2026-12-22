import { screen } from '@testing-library/react';

import { Layout } from '@components/layout/Layout';

import { renderWithProviders } from '../../testUtils';

describe('Layout', () => {
  it('shows the TMDB logo and the mandatory TMDB notice', () => {
    renderWithProviders(<Layout />);

    expect(screen.getByRole('img', { name: 'TMDB' })).toHaveAttribute('src', '/tmdb-logo.svg');
    expect(
      screen.getByText('This product uses the TMDB API but is not endorsed or certified by TMDB.'),
    ).toBeInTheDocument();
  });

  it('credits JustWatch for the platform data, with a link to its site', () => {
    renderWithProviders(<Layout />);

    expect(screen.getByText(/Plateformes de diffusion fournies par/)).toBeInTheDocument();
    expect(screen.getByRole('link', { name: 'JustWatch' })).toHaveAttribute('href', 'https://www.justwatch.com/fr');
  });

  it('links the Plaid logo to the home page', () => {
    renderWithProviders(<Layout />);

    expect(screen.getByRole('link', { name: 'Plaid' })).toHaveAttribute('href', '/');
  });
});
