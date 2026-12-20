import type { ReactElement, ReactNode } from 'react';
import { MemoryRouter } from 'react-router';

import { render, type RenderOptions } from '@testing-library/react';

import type { MockLink } from '@apollo/client/testing';
import { MockedProvider } from '@apollo/client/testing/react';

import { createCache } from '@graphql/client';

import { CurrentUrl } from './test/CurrentUrl';

type RenderWithProvidersOptions = Omit<RenderOptions, 'wrapper'> & {
  mocks?: MockLink.MockedResponse[];
  // Initial URL, e.g. '/?type=series'.
  route?: string;
};

// Renders `ui` inside every provider the app needs, with GraphQL answered by `mocks`
// and the same cache configuration as the app (pagination included).
export function renderWithProviders(
  ui: ReactElement,
  { mocks = [], route = '/', ...options }: RenderWithProvidersOptions = {},
) {
  function Providers({ children }: { children: ReactNode }) {
    return (
      <MockedProvider
        mocks={mocks}
        cache={createCache()}
      >
        <MemoryRouter initialEntries={[route]}>
          {children}
          <CurrentUrl />
        </MemoryRouter>
      </MockedProvider>
    );
  }

  return render(ui, { wrapper: Providers, ...options });
}
