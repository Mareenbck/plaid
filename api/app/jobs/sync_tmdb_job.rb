# Nightly catalogue sync from TMDB: weekly trends plus the most popular titles available in France
# (subscription, free or with ads), imported with their genres, keywords, IMDb id and platforms.
# Titles already in the catalogue are refreshed too, even when they left every list: that is how a departure
# from a platform is seen.
# Safe to run again: titles are updated in place. Run by hand with `bin/rails tmdb:sync`.
#
# Never two syncs at once: they would double the TMDB traffic and fight over the same titles' genres.
# - Two enqueued jobs: Solid Queue keeps the second one waiting (limits_concurrency).
# - Any other overlap, e.g. `tmdb:sync` (perform_now, outside Solid Queue) during the nightly job:
#   a PostgreSQL advisory lock makes the second sync stop at once with AlreadyRunning.
class SyncTmdbJob < ApplicationJob
  queue_as :default
  limits_concurrency to: 1, key: "sync_tmdb", duration: 3.hours

  AlreadyRunning = Class.new(StandardError)
  # Raised when TMDB or the import keeps failing: a general outage, not a few odd titles.
  TooManyFailures = Class.new(StandardError)

  # Our kind => TMDB's.
  KINDS = { "movie" => "movie", "series" => "tv" }.freeze

  TRENDING_PAGES = 2
  DISCOVER_PAGES = 10 # 20 titles per page
  MIN_VOTE_COUNT = 20 # below that, a title is too confidential to be rated (spike 1.0)
  # News, Reality, Soap, Talk: shows that are not series (spike 1.0).
  EXCLUDED_GENRE_IDS = [ 10763, 10764, 10766, 10767 ].freeze
  # A few titles may fail on their own; this many in a row means an outage, and the job fails instead of
  # spending an hour retrying every remaining title and ending as a silent success.
  MAX_CONSECUTIVE_FAILURES = 5
  # Any constant integer: the key of the advisory lock, shared by every process on the database.
  LOCK_ID = Zlib.crc32("sync_tmdb")
  # Errors that only concern one title. Anything else (database down, unexpected bug) fails the job at once.
  TITLE_ERRORS = [ TmdbClient::Error, ActiveRecord::RecordInvalid, KeyError ].freeze

  # `removed`: titles already in the catalogue that TMDB no longer knows (deleted or merged into another one).
  Result = Struct.new(:created, :updated, :excluded, :removed, :failed) do
    def to_s = "#{created} created, #{updated} updated, #{excluded} excluded, #{removed} removed, #{failed} failed"
  end

  def perform
    with_lock do
      genres = sync_genres
      result = sync_titles
      Rails.logger.info("[SyncTmdbJob] #{genres} genres, #{result}")
      result
    end
  end

  private

  # The lock belongs to a database session: hold the same connection for the whole sync, and release it even on failure.
  def with_lock
    ActiveRecord::Base.connection_pool.with_connection do |connection|
      locked = connection.select_value("SELECT pg_try_advisory_lock(#{LOCK_ID})")
      raise AlreadyRunning, "A TMDB sync is already running: wait for it to finish" unless locked

      begin
        yield
      ensure
        connection.select_value("SELECT pg_advisory_unlock(#{LOCK_ID})")
      end
    end
  end

  def sync_genres
    Tmdb::GenreImporter.new.call(KINDS.transform_values { |tmdb_kind| client.genres(tmdb_kind) })
  end

  def sync_titles
    result = Result.new(0, 0, 0, 0, 0)
    consecutive_failures = 0
    KINDS.each do |kind, tmdb_kind|
      known_ids = Title.where(kind: kind).order(:id).pluck(:tmdb_id).to_set
      (candidate_ids(tmdb_kind) | known_ids.to_a).each do |tmdb_id|
        outcome = sync_title(kind, tmdb_kind, tmdb_id, known: known_ids.include?(tmdb_id))
        result[outcome] += 1
        consecutive_failures = outcome == :failed ? consecutive_failures + 1 : 0
        raise TooManyFailures, "#{consecutive_failures} titles failed in a row, sync stopped: #{result}" if consecutive_failures >= MAX_CONSECUTIVE_FAILURES
      end
    end
    result
  end

  def client
    @client ||= TmdbClient.new
  end

  def availability_sync
    @availability_sync ||= Tmdb::AvailabilitySync.new
  end

  def importer
    @importer ||= Tmdb::TitleImporter.new(availability_sync: availability_sync)
  end

  def candidate_ids(tmdb_kind)
    ids = (1..TRENDING_PAGES).flat_map { |page| result_ids(client.trending(tmdb_kind, page: page)) }
    (1..DISCOVER_PAGES).each do |page|
      response = client.discover(tmdb_kind, discover_params(page))
      ids.concat(result_ids(response))
      break if page >= response.fetch("total_pages", 0)
    end
    ids.uniq
  end

  def result_ids(response)
    response.fetch("results", []).map { |result| result.fetch("id") }
  end

  def discover_params(page)
    {
      watch_region: "FR",
      with_watch_monetization_types: Availability::INCLUDED_OFFER_TYPES.join("|"),
      without_genres: EXCLUDED_GENRE_IDS.join("|"),
      "vote_count.gte": MIN_VOTE_COUNT,
      sort_by: "popularity.desc",
      page: page
    }
  end

  # Returns the Result member to increment. The selection rules only decide which titles enter the catalogue:
  # a known title is always refreshed, so that leaving its last platform closes its availabilities.
  def sync_title(kind, tmdb_kind, tmdb_id, known:)
    details = client.details(tmdb_kind, tmdb_id)
    return :excluded if !known && excluded?(details)

    importer.call(kind, details)
  rescue TmdbClient::NotFoundError => error
    known ? remove(kind, tmdb_id) : skip(tmdb_kind, tmdb_id, error)
  rescue TmdbClient::AuthenticationError
    raise
  rescue *TITLE_ERRORS => error
    skip(tmdb_kind, tmdb_id, error)
  end

  # TMDB deletes or merges records now and then. For a title already in the catalogue, that is a state, not a
  # failure: it has left every platform. The title stays, with its history, for the alerts.
  def remove(kind, tmdb_id)
    availability_sync.close_all(Title.find_by!(tmdb_id: tmdb_id, kind: kind), synced_on: Date.current)
    Rails.logger.info("[SyncTmdbJob] #{kind} #{tmdb_id} no longer on TMDB: availabilities closed")
    :removed
  end

  def skip(tmdb_kind, tmdb_id, error)
    Rails.logger.warn("[SyncTmdbJob] #{tmdb_kind} #{tmdb_id} skipped: #{error.class}: #{error.message}")
    :failed
  end

  # Trends are not filtered by TMDB, so every rule is checked again on the details.
  def excluded?(details)
    genre_ids = details.fetch("genres", []).map { |genre| genre["id"] }
    (genre_ids & EXCLUDED_GENRE_IDS).any? ||
      details["vote_count"].to_i < MIN_VOTE_COUNT ||
      !included_in_france?(details)
  end

  def included_in_france?(details)
    offers = details.dig("watch/providers", "results", "FR") || {}
    Availability::INCLUDED_OFFER_TYPES.any? { |offer_type| offers[offer_type].present? }
  end
end
