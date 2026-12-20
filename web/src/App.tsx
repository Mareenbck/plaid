import { Navigate, Route, Routes } from 'react-router';

import { Layout } from '@components/layout/Layout';
import { CatalogView } from '@scenes/catalog/CatalogView';

export function App() {
  return (
    <Routes>
      <Route element={<Layout />}>
        <Route
          index
          element={<CatalogView />}
        />
        <Route
          path="*"
          element={
            <Navigate
              to="/"
              replace
            />
          }
        />
      </Route>
    </Routes>
  );
}
