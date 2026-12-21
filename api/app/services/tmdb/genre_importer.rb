module Tmdb
  # Stores TMDB's official genre lists, so that every genre is known with the kinds it is offered for,
  # even before an imported title carries it (e.g. "War & Politics", series only).
  class GenreImporter
    # `genres_by_kind`: our kind ("movie" or "series") => TMDB's list for it ([{ "id" => 18, "name" => "Drame" }, ...]).
    # Returns the number of genres stored.
    def call(genres_by_kind)
      rows = rows(genres_by_kind)
      Genre.upsert_all(rows, unique_by: :tmdb_id) if rows.any?
      rows.size
    end

    private

    # A genre in both lists is one row with both kinds; TMDB names it the same way in both.
    def rows(genres_by_kind)
      genres_by_kind.flat_map { |kind, genres| genres.map { |genre| [ kind, genre ] } }
        .group_by { |_kind, genre| genre.fetch("id") }
        .map do |tmdb_id, entries|
          { tmdb_id: tmdb_id, name: entries.first.last.fetch("name"), kinds: entries.map(&:first).uniq.sort }
        end
    end
  end
end
