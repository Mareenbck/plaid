import usePing from '../../graphql/status/usePing';

export function ApiStatus() {
  const { data, loading, error } = usePing();

  if (loading) {
    return <p role="status">Connexion à l'API…</p>;
  }

  if (error) {
    return <p role="alert">API injoignable : {error.message}</p>;
  }

  return <p role="status">API connectée : {data?.ping}</p>;
}
