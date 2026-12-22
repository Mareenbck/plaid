# One rating of a title from one source: as the source wrote it (`raw_value`) and on a 0-100 scale (`score`), with
# the part of the raw response it comes from (the whole responses are on titles: tmdb_payload, omdb_payload).
# TMDB comes with the nightly TMDB sync; IMDb, Rotten Tomatoes and Metacritic from OMDb.
# A source without a rating for the title ("N/A") has no row.
class TitleSource < ApplicationRecord
  # Also the order of Title#ratings in the API.
  SOURCES = %w[imdb rotten_tomatoes metacritic tmdb].freeze
  OMDB_SOURCES = %w[imdb rotten_tomatoes metacritic].freeze

  enum :source, SOURCES.index_by(&:itself), validate: true

  belongs_to :title

  validates :raw_value, presence: true
  validates :score, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }
  validates :fetched_at, presence: true

  # A rating out of 10 ("8.8", 8.268) on the 0-100 scale. BigDecimal, so that 8.8 gives 88.0 and not 88.00000000000001.
  def self.score_out_of_ten(value)
    (BigDecimal(value.to_s) * 10).to_f
  end

  # Sets the ratings of `title` from `sources` to exactly `ratings`, { source => { raw_value:, score:, votes_count:,
  # payload: } }: the sources left out are deleted, so a rating that became "N/A" does not stay.
  def self.record(title, sources, ratings, fetched_at:)
    transaction do
      where(title: title, source: sources - ratings.keys).delete_all
      next if ratings.empty?

      rows = ratings.map do |source, attributes|
        { title_id: title.id, source: source, votes_count: nil, payload: {}, fetched_at: fetched_at }.merge(attributes)
      end
      upsert_all(rows, unique_by: %i[title_id source])
    end
  end
end
