module Omdb
  # Records the IMDb, Rotten Tomatoes and Metacritic ratings of a title from its OMDb record, on a 0-100 scale:
  # IMDb 8.8/10 gives 88, Rotten Tomatoes 86% gives 86, Metacritic 74/100 gives 74. "N/A" gives no rating.
  # OMDb has no Rotten Tomatoes nor Metacritic for series (spike 1.0): they only get IMDb.
  #
  # The IMDb id comes from TMDB and is nearly always right; the record is still checked (same type, year within one
  # year) so that a wrong match never gives a title someone else's ratings (spike 1.0). When TMDB changes the IMDb id,
  # Tmdb::TitleImporter drops these ratings.
  #
  # The whole record is kept once, in titles.omdb_payload, even without any rating; each rating keeps its own part.
  class RatingsImporter
    OMDB_TYPES = { "movie" => "movie", "series" => "series" }.freeze
    MAX_YEAR_GAP = 1

    def initialize(logger: Rails.logger)
      @logger = logger
    end

    # Returns :imported, or :mismatched when the record is not this title's.
    def call(title, record, checked_at: Time.current)
      return mismatch(title, record, checked_at) unless matches?(title, record)

      TitleSource.record(title, TitleSource::OMDB_SOURCES, ratings(record), fetched_at: checked_at)
      title.update_columns(omdb_checked_at: checked_at, omdb_payload: record)
      :imported
    end

    # OMDb does not know the IMDb id: no OMDb rating, and no new try before the next refresh.
    def not_found(title, checked_at: Time.current)
      forget(title, checked_at, payload: nil)
      :not_found
    end

    # OMDb failed on this title: its ratings and last record stay as they are, and it is asked again in a week rather
    # than every night.
    def postpone(title, checked_at: Time.current)
      title.update_columns(omdb_checked_at: checked_at)
      :failed
    end

    private

    def mismatch(title, record, checked_at)
      @logger.warn("[Omdb::RatingsImporter] #{title.kind} #{title.imdb_id} (#{title.release_year || 'no year'}): " \
                   "OMDb answered #{record['Type'].inspect} #{record['Title'].inspect} (#{record['Year']}), ratings not recorded")
      forget(title, checked_at, payload: record)
      :mismatched
    end

    # Ratings recorded before are dropped too: they are no longer known to be this title's. The record is kept to
    # check a rejection later.
    def forget(title, checked_at, payload:)
      TitleSource.record(title, TitleSource::OMDB_SOURCES, {}, fetched_at: checked_at)
      title.update_columns(omdb_checked_at: checked_at, omdb_payload: payload)
    end

    # A missing year on either side cannot be checked: the type alone decides then.
    def matches?(title, record)
      return false unless record["Type"] == OMDB_TYPES.fetch(title.kind)

      omdb_year = record["Year"].to_s[/\d{4}/]&.to_i # "1999", or "1994–2004" for a series
      title.release_year.nil? || omdb_year.nil? || (omdb_year - title.release_year).abs <= MAX_YEAR_GAP
    end

    def ratings(record)
      {
        "imdb" => imdb(record),
        "rotten_tomatoes" => rotten_tomatoes(record),
        "metacritic" => metacritic(record)
      }.compact
    end

    def imdb(record)
      value = record["imdbRating"].to_s
      return unless value.match?(/\A\d{1,2}(\.\d)?\z/) && value.to_f <= 10

      { raw_value: value, score: TitleSource.score_out_of_ten(value), votes_count: votes(record["imdbVotes"]),
        payload: record.slice("imdbRating", "imdbVotes") }
    end

    # Only in "Ratings": { "Source": "Rotten Tomatoes", "Value": "86%" }.
    def rotten_tomatoes(record)
      entry = Array(record["Ratings"]).find { |rating| rating["Source"] == "Rotten Tomatoes" }
      value = entry&.dig("Value").to_s
      percent = value[/\A(\d{1,3})%\z/, 1]&.to_i
      { raw_value: value, score: percent.to_f, payload: entry } if percent && percent <= 100
    end

    def metacritic(record)
      value = record["Metascore"].to_s
      { raw_value: value, score: value.to_f, payload: record.slice("Metascore") } if value.match?(/\A\d{1,3}\z/) && value.to_i <= 100
    end

    # "2,100,000" => 2100000; "N/A" => nil.
    def votes(value)
      count = value.to_s.delete(",")
      count.to_i if count.match?(/\A\d+\z/)
    end
  end
end
