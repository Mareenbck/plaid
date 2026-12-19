# Plaid

Recommandations hebdomadaires de films et de séries disponibles en France.

Monorepo : `api/` (Rails 8, mode API, PostgreSQL) et `web/` (React + TypeScript, Vite).

## Prérequis

Sur macOS :

- [Homebrew](https://brew.sh), Git
- [mise](https://mise.jdx.dev) (`brew install mise`), activé dans le shell : `eval "$(mise activate zsh)"` dans `~/.zshrc`
- Docker (Docker Desktop ou équivalent)
- Command Line Tools à jour (`xcode-select --install`) : un clang trop ancien fait échouer la compilation des gems natives (`stdckdint.h` introuvable)

Les versions de Ruby et Node sont fixées dans `.mise.toml`. Rien d'autre à installer : PostgreSQL tourne dans Docker.

## Installation

```bash
git clone https://github.com/Mareenbck/plaid.git
cd plaid
bin/setup   # Ruby/Node, base PostgreSQL, gems, paquets npm, données de démo
bin/dev     # API + front
```

| Service    | URL                      |
| ---------- | ------------------------ |
| API Rails  | http://localhost:3100    |
| Healthcheck| http://localhost:3100/up |
| Front Vite | http://localhost:5180    |
| PostgreSQL | `localhost:5434` (utilisateur et mot de passe `plaid`) |

`Ctrl+C` arrête l'API et le front. La base reste lancée : `docker compose down` pour l'arrêter.

## Commandes

| Action      | Commande                          |
| ----------- | --------------------------------- |
| Tests API   | `cd api && bundle exec rspec`     |
| Lint API    | `cd api && bundle exec rubocop`   |
| Types GraphQL | `cd web && npm run codegen` (régénère `api/schema.graphql` puis `web/src/@types/graphql.d.ts`) |
| Lint front  | `cd web && npm run lint`          |
| Tests front | `cd web && npm test`              |
| Format front| `cd web && npm run format` (vérifier : `npm run format:check`) |

## CI

CircleCI (`.circleci/config.yml`) lance deux jobs sur chaque push :

- **api** : RuboCop, puis RSpec sur PostgreSQL 17
- **web** : ESLint, Prettier, types GraphQL à jour, Jest, build

Une PR ne peut pas être mergée sur `main` si l'un des deux jobs échoue.

## Déploiement (Kamal)

Une instance Scaleway **DEV1-S** (Amsterdam, x86) avec Rails, Solid Queue et PostgreSQL (accessoire Kamal), HTTPS automatique via Let's Encrypt. Le front est construit dans la même image Docker (`Dockerfile` à la racine) et servi par Rails.

### Première mise en ligne

1. Créer le serveur (Ubuntu, clé SSH ajoutée), puis un enregistrement DNS **A** du domaine vers son IP.
2. Remplacer les `TODO` de `api/config/deploy.yml` (IP du serveur, deux fois). Le domaine est `plaidtime.fr` (DNS chez OVH).
3. Créer un bucket privé Scaleway Object Storage (région `fr-par`, différente du serveur) et une clé d'API réservée aux sauvegardes.
4. Ajouter les secrets dans les credentials : `cd api && mise x -- bin/rails credentials:edit`

   ```yaml
   database:
     password: <mot de passe long et aléatoire>
   backup:
     endpoint: https://s3.fr-par.scw.cloud
     region: fr-par
     bucket: <nom du bucket>
     access_key_id: <clé>
     secret_access_key: <secret>
   tmdb:
     read_access_token: <« API Read Access Token » TMDB>
   omdb:
     api_key: <clé OMDb, quota gratuit de 1 000 requêtes par jour>
   ```

   Ces clés ne vont jamais dans le code : on les lit avec `Rails.application.credentials.dig(:tmdb, :read_access_token)`.

5. `cd api && mise x -- bin/kamal setup` (installe Docker sur le serveur, lance PostgreSQL, déploie).

### Redéployer

```bash
cd api && mise x -- bin/kamal deploy   # déploie le commit courant (committer avant)
```

Autres commandes : `bin/kamal logs`, `bin/kamal console`, `bin/kamal backup` (sauvegarde immédiate).

### Sauvegardes

`DatabaseBackupJob` tourne chaque nuit à 3 h (heure de Paris) : `pg_dump` de la base, envoi sur le bucket sous `postgres/`, suppression des sauvegardes de plus de 30 jours. Pour restaurer, télécharger un fichier `.dump` puis :

```bash
pg_restore --clean --no-owner -d plaid_production <fichier>.dump
```

`api/config/master.key` est indispensable pour déployer : la garder dans un gestionnaire de mots de passe.
