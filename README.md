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
