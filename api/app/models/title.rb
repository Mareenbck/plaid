# A film or a series from the TMDB catalogue, available in France.
class Title < ApplicationRecord
  POSTER_BASE_URL = "https://image.tmdb.org/t/p/".freeze
  POSTER_SIZE = "w342".freeze
  IMDB_ID_FORMAT = /\Att\d+\z/

  enum :kind, { movie: "movie", series: "series" }, validate: true

  has_many :title_genres, -> { order(:position) }, dependent: :delete_all, inverse_of: :title
  has_many :genres, through: :title_genres
  has_many :title_keywords, dependent: :delete_all
  has_many :keywords, through: :title_keywords

  validates :tmdb_id, presence: true, numericality: { only_integer: true, greater_than: 0 },
    uniqueness: { scope: :kind }
  validates :title, presence: true
  validates :imdb_id, format: { with: IMDB_ID_FORMAT }, allow_nil: true

  # Most popular first; the id breaks ties so pagination stays stable.
  scope :by_popularity, -> { order(popularity: :desc, id: :asc) }

  def poster_url
    "#{POSTER_BASE_URL}#{POSTER_SIZE}#{poster_path}" if poster_path.present?
  end

  def release_year
    release_date&.year
  end
end
