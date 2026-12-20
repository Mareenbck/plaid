# Nightly catalogue sync from TMDB: weekly trends plus the most popular titles available in France
# (subscription, free or with ads), imported with their genres, keywords and IMDb id.
# Safe to run again: titles are updated in place. Run by hand with `bin/rails tmdb:sync`.
class SyncTmdbJob < ApplicationJob
  queue_as :default
  # Never two syncs at once (a manual run during the nightly one): they would double the TMDB traffic for nothing.
  limits_concurrency to: 1, key: "sync_tmdb", duration: 3.hours

  # Our kind => TMDB's.
  KINDS = { "movie" => "movie", "series" => "tv" }.freeze

  TRENDING_PAGES = 2
  DISCOVER_PAGES = 10 # 20 titles per page
  MIN_VOTE_COUNT = 20 # below that, a title is too confidential to be rated (spike 1.0)
  INCLUDED_OFFERS = %w[flatrate free ads].freeze
  # News, Reality, Soap, Talk: shows that are not series (spike 1.0).
  EXCLUDED_GENRE_IDS = [ 10763, 10764, 10766, 10767 ].freeze

  Result = Struct.new(:created, :updated, :excluded, :failed) do
    def to_s = "#{created} created, #{updated} updated, #{excluded} excluded, #{failed} failed"
  end

  def perform
    result = Result.new(0, 0, 0, 0)
    KINDS.each do |kind, tmdb_kind|
      candidate_ids(tmdb_kind).each { |tmdb_id| result[sync_title(kind, tmdb_kind, tmdb_id)] += 1 }
    end
    Rails.logger.info("[SyncTmdbJob] #{result}")
    result
  end

  private

  def client
    @client ||= TmdbClient.new
  end

  def importer
    @importer ||= Tmdb::TitleImporter.new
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
      with_watch_monetization_types: INCLUDED_OFFERS.join("|"),
      without_genres: EXCLUDED_GENRE_IDS.join("|"),
      "vote_count.gte": MIN_VOTE_COUNT,
      sort_by: "popularity.desc",
      page: page
    }
  end

  # Returns the Result member to increment.
  def sync_title(kind, tmdb_kind, tmdb_id)
    details = client.details(tmdb_kind, tmdb_id)
    return :excluded if excluded?(details)

    importer.call(kind, details)
  rescue TmdbClient::AuthenticationError
    raise
  rescue TmdbClient::Error, ActiveRecord::ActiveRecordError, KeyError => error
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
    INCLUDED_OFFERS.any? { |offer| offers[offer].present? }
  end
end
