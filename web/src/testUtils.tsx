import type { ReactElement, ReactNode } from 'react';

import { render, type RenderOptions } from '@testing-library/react';

import type { MockLink } from '@apollo/client/testing';
import { MockedProvider } from '@apollo/client/testing/react';

type RenderWithProvidersOptions = Omit<RenderOptions, 'wrapper'> & {
  mocks?: MockLink.MockedResponse[];
};

// Renders `ui` inside every provider the app needs, with GraphQL answered by `mocks`.
export function renderWithProviders(ui: ReactElement, { mocks = [], ...options }: RenderWithProvidersOptions = {}) {
  function Providers({ children }: { children: ReactNode }) {
    return <MockedProvider mocks={mocks}>{children}</MockedProvider>;
  }

  return render(ui, { wrapper: Providers, ...options });
}
