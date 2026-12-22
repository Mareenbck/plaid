module Tmdb
  # Turns a TMDB details response (with external_ids, keywords and watch/providers appended) into a Title with its
  # genres, keywords and availabilities in France. Idempotent: a title is found by (tmdb_id, kind) and updated in place.
  class TitleImporter
    def initialize(availability_sync: AvailabilitySync.new)
      @availability_sync = availability_sync
    end

    # `kind` is ours: "movie" or "series". Returns :created or :updated.
    def call(kind, details, synced_at: Time.current)
      Title.transaction do
        title = Title.find_or_initialize_by(tmdb_id: details.fetch("id"), kind: kind)
        status = title.new_record? ? :created : :updated
        title.assign_attributes(attributes(details, synced_at))
        title.save!
        replace_genres(title, details.fetch("genres", []))
        replace_keywords(title, keyword_entries(details))
        @availability_sync.call(title, details, synced_on: synced_at.to_date)
        status
      end
    end

    private

    def attributes(details, synced_at)
      {
        title: details["title"].presence || details["name"],
        original_title: details["original_title"].presence || details["original_name"],
        release_date: (details["release_date"].presence || details["first_air_date"]).presence,
        poster_path: details["poster_path"].presence,
        overview: details["overview"].presence,
        popularity: details["popularity"].to_f,
        imdb_id: imdb_id(details),
        tmdb_payload: details,
        synced_at: synced_at
      }
    end

    # TMDB sometimes sends "" or a malformed id: better no IMDb id than a title that cannot be saved.
    # A malformed one is logged, since a title without IMDb id gets no OMDb ratings.
    def imdb_id(details)
      value = details.dig("external_ids", "imdb_id")
      return value if value.is_a?(String) && value.match?(Title::IMDB_ID_FORMAT)

      Rails.logger.warn("[Tmdb::TitleImporter] #{details['id']}: malformed IMDb id #{value.inspect} dropped") if value.present?
      nil
    end

    # Films list keywords under "keywords", series under "results".
    def keyword_entries(details)
      keywords = details["keywords"] || {}
      keywords["keywords"] || keywords["results"] || []
    end

    def replace_genres(title, entries)
      genres = upsert(Genre, entries)
      title.title_genres.delete_all
      rows = entries.each_with_index.map do |entry, position|
        { title_id: title.id, genre_id: genres.fetch(entry["id"]).id, position: position }
      end
      TitleGenre.insert_all(rows) if rows.any?
    end

    def replace_keywords(title, entries)
      keywords = upsert(Keyword, entries)
      title.title_keywords.delete_all
      rows = keywords.values.map { |keyword| { title_id: title.id, keyword_id: keyword.id } }
      TitleKeyword.insert_all(rows) if rows.any?
    end

    # Creates missing records and renames existing ones; returns them indexed by TMDB id.
    def upsert(model, entries)
      rows = entries.map { |entry| { tmdb_id: entry.fetch("id"), name: entry.fetch("name") } }.uniq { |row| row[:tmdb_id] }
      return {} if rows.empty?

      model.upsert_all(rows, unique_by: :tmdb_id)
      model.where(tmdb_id: rows.pluck(:tmdb_id)).index_by(&:tmdb_id)
    end
  end
end
