# Nightly IMDb, Rotten Tomatoes and Metacritic ratings from OMDb, within the free quota of 1,000 requests a day.
# Run by hand with `bin/rails omdb:enrich`: the budget is shared, so running it again the same day only spends
# what is left.
#
# Order: titles never asked first, then titles asked 7 days ago or more; the most popular first in each group.
# A title is asked at most once a week, whatever OMDb answered. Titles without IMDb id are left out.
class EnrichOmdbJob < ApplicationJob
  queue_as :default
  limits_concurrency to: 1, key: "enrich_omdb", duration: 2.hours

  TooManyFailures = Class.new(StandardError)

  # Calendar days: a title asked on Monday is asked again from the next Monday, at any hour.
  REFRESH_AFTER_DAYS = 7
  # A few titles may fail on their own; this many in a row means an outage.
  MAX_CONSECUTIVE_FAILURES = 5

  Result = Struct.new(:imported, :mismatched, :not_found, :failed, :quota_reached) do
    def to_s
      summary = "#{imported} imported, #{mismatched} mismatched, #{not_found} not found, #{failed} failed"
      quota_reached ? "#{summary}, stopped at the daily quota" : summary
    end
  end

  def perform
    result = Result.new(0, 0, 0, 0, false)
    enrich_all(result)
    Rails.logger.info("[EnrichOmdbJob] #{result} (#{ApiUsage.used(OmdbClient::PROVIDER)} OMDb requests today)")
    result
  end

  private

  def enrich_all(result)
    consecutive_failures = 0
    candidates(client.remaining_today).each do |title|
      outcome = enrich(title)
      result[outcome] += 1
      consecutive_failures = outcome == :failed ? consecutive_failures + 1 : 0
      raise TooManyFailures, "#{consecutive_failures} titles failed in a row, enrichment stopped: #{result}" if consecutive_failures >= MAX_CONSECUTIVE_FAILURES
    end
    result.quota_reached = client.remaining_today.zero?
  rescue OmdbClient::QuotaReached => error
    Rails.logger.info("[EnrichOmdbJob] #{error.message}")
    result.quota_reached = true
  end

  # Only the columns the import needs: tmdb_payload is heavy and not used here.
  def candidates(limit)
    Title.where.not(imdb_id: nil)
      .where("omdb_checked_at IS NULL OR omdb_checked_at < ?", (REFRESH_AFTER_DAYS - 1).days.ago.beginning_of_day)
      .order(Arel.sql("omdb_checked_at IS NULL DESC"), popularity: :desc, id: :asc)
      .limit(limit)
      .select(:id, :kind, :imdb_id, :release_date)
  end

  # An error OMDb gives about the title itself can last: the title waits a week. Any other failure (network, 5xx)
  # leaves it unchecked, to be tried again the next night.
  def enrich(title)
    importer.call(title, client.title(title.imdb_id))
  rescue OmdbClient::NotFoundError
    importer.not_found(title)
  rescue OmdbClient::QuotaReached, OmdbClient::AuthenticationError
    raise
  rescue OmdbClient::TitleError => error
    skip(title, error, "asked again in a week")
    importer.postpone(title)
  rescue OmdbClient::Error => error
    skip(title, error, "asked again tomorrow")
  end

  def skip(title, error, next_try)
    Rails.logger.warn("[EnrichOmdbJob] #{title.kind} #{title.imdb_id} skipped (#{next_try}): #{error.message}")
    :failed
  end

  def client
    @client ||= OmdbClient.new
  end

  def importer
    @importer ||= Omdb::RatingsImporter.new
  end
end
