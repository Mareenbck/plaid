import { useEffect } from 'react';

import usePing from '@graphql/status/usePing';

export function ApiStatus() {
  const { data, loading, error } = usePing();

  useEffect(() => {
    if (error) {
      console.error('Ping query failed', error);
    }
  }, [error]);

  if (loading) {
    return <p role="status">Connexion à l'API…</p>;
  }

  if (error) {
    return <p role="alert">API injoignable. Vérifie que le serveur tourne.</p>;
  }

  return <p role="status">API connectée : {data?.ping}</p>;
}
