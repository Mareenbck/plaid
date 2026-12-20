import { useLocation } from 'react-router';

// Exposes the router's current URL so tests can check what a reload would keep.
export function CurrentUrl() {
  const { pathname, search } = useLocation();

  return <span data-testid="current-url">{`${pathname}${search}`}</span>;
}
