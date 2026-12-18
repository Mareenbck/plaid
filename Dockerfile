# syntax=docker/dockerfile:1
# check=error=true

# Production image for Plaid: the Rails API, serving the Vite front-end build.
# Built by Kamal from the repo root (see api/config/deploy.yml). To build by hand:
#   docker build -t plaid .
#   docker run -d -p 80:80 -e RAILS_MASTER_KEY=<value from api/config/master.key> --name plaid plaid

# Keep in sync with api/.ruby-version and .mise.toml
ARG RUBY_VERSION=3.4.13
ARG NODE_VERSION=24.23.0

# Front-end build stage: produces web/dist
FROM docker.io/library/node:$NODE_VERSION-slim AS web

WORKDIR /web

COPY web/package.json web/package-lock.json ./
RUN npm ci

COPY web/ ./
# index.html is set apart: it must not land in public/ (see final stage)
RUN npm run build && mkdir spa && mv dist/index.html spa/index.html


FROM docker.io/library/ruby:$RUBY_VERSION-slim AS base

# Rails app lives here
WORKDIR /rails

# Install base packages (postgresql-client provides pg_dump for DatabaseBackupJob)
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y curl libjemalloc2 postgresql-client && \
    ln -s /usr/lib/$(uname -m)-linux-gnu/libjemalloc.so.2 /usr/local/lib/libjemalloc.so && \
    rm -rf /var/lib/apt/lists /var/cache/apt/archives

# Set production environment variables and enable jemalloc for reduced memory usage and latency.
ENV RAILS_ENV="production" \
    BUNDLE_DEPLOYMENT="1" \
    BUNDLE_PATH="/usr/local/bundle" \
    BUNDLE_WITHOUT="development:test" \
    LD_PRELOAD="/usr/local/lib/libjemalloc.so"

# Throw-away build stage to reduce size of final image
FROM base AS build

# Install packages needed to build gems
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y build-essential git libpq-dev libyaml-dev pkg-config && \
    rm -rf /var/lib/apt/lists /var/cache/apt/archives

# Install application gems
COPY api/vendor/* ./vendor/
COPY api/Gemfile api/Gemfile.lock ./

RUN bundle install && \
    rm -rf ~/.bundle/ "${BUNDLE_PATH}"/ruby/*/cache "${BUNDLE_PATH}"/ruby/*/bundler/gems/*/.git && \
    # -j 1 disable parallel compilation to avoid a QEMU bug: https://github.com/rails/bootsnap/issues/495
    bundle exec bootsnap precompile -j 1 --gemfile

# Copy application code
COPY api/ ./

# Precompile bootsnap code for faster boot times.
# -j 1 disable parallel compilation to avoid a QEMU bug: https://github.com/rails/bootsnap/issues/495
RUN bundle exec bootsnap precompile -j 1 app/ lib/


# Final stage for app image
FROM base

# Run and own only the runtime files as a non-root user for security
RUN groupadd --system --gid 1000 rails && \
    useradd rails --uid 1000 --gid 1000 --create-home --shell /bin/bash
USER 1000:1000

# Copy built artifacts: gems, application
COPY --chown=rails:rails --from=build "${BUNDLE_PATH}" "${BUNDLE_PATH}"
COPY --chown=rails:rails --from=build /rails /rails

# Front-end: hashed assets go to public/ (served with a long cache by Rails/Thruster),
# index.html goes outside public/ so SpaController serves it without cache.
COPY --chown=rails:rails --from=web /web/dist/ /rails/public/
COPY --chown=rails:rails --from=web /web/spa/index.html /rails/frontend/index.html

# Entrypoint prepares the database.
ENTRYPOINT ["/rails/bin/docker-entrypoint"]

# Start server via Thruster by default, this can be overwritten at runtime
EXPOSE 80
CMD ["./bin/thrust", "./bin/rails", "server"]
