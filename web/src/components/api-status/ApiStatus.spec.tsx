import { screen } from '@testing-library/react';

import { ApiStatus } from '@components/api-status/ApiStatus';
import { pingGraphQLErrorMock, pingNetworkErrorMock, pingSuccessMock } from '@graphql/status/status.mocks';

import { renderWithProviders } from '../../testUtils';

const UNREACHABLE_MESSAGE = 'API injoignable. Vérifie que le serveur tourne.';

describe('ApiStatus', () => {
  describe('while the API has not answered yet', () => {
    it('shows a connecting message', () => {
      renderWithProviders(<ApiStatus />, { mocks: [pingSuccessMock] });

      expect(screen.getByRole('status')).toHaveTextContent("Connexion à l'API…");
    });
  });

  describe('when the API answers', () => {
    it('shows the value returned by the API', async () => {
      renderWithProviders(<ApiStatus />, { mocks: [pingSuccessMock] });

      expect(await screen.findByText('API connectée : pong')).toBeInTheDocument();
    });
  });

  describe('when the API cannot be reached', () => {
    let consoleErrorSpy: jest.SpyInstance;

    beforeEach(() => {
      consoleErrorSpy = jest.spyOn(console, 'error').mockImplementation(() => undefined);
    });

    afterEach(() => {
      consoleErrorSpy.mockRestore();
    });

    it('shows an alert on a network error', async () => {
      renderWithProviders(<ApiStatus />, { mocks: [pingNetworkErrorMock] });

      expect(await screen.findByRole('alert')).toHaveTextContent(UNREACHABLE_MESSAGE);
    });

    it('shows an alert when the API returns a GraphQL error', async () => {
      renderWithProviders(<ApiStatus />, { mocks: [pingGraphQLErrorMock] });

      expect(await screen.findByRole('alert')).toHaveTextContent(UNREACHABLE_MESSAGE);
    });

    it('does not show the technical error message to the user', async () => {
      renderWithProviders(<ApiStatus />, { mocks: [pingNetworkErrorMock] });

      await screen.findByRole('alert');

      expect(screen.queryByText(/Failed to fetch/)).not.toBeInTheDocument();
    });

    it('logs the technical error to the console for debugging', async () => {
      renderWithProviders(<ApiStatus />, { mocks: [pingNetworkErrorMock] });

      await screen.findByRole('alert');

      expect(consoleErrorSpy).toHaveBeenCalledWith('Ping query failed', expect.any(Error));
    });
  });
});
