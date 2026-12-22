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
  has_many :availabilities, dependent: :delete_all
  has_many :current_availabilities, -> { current }, class_name: "Availability", inverse_of: :title
  has_many :title_sources, dependent: :delete_all

  validates :tmdb_id, presence: true, numericality: { only_integer: true, greater_than: 0 },
    uniqueness: { scope: :kind }
  validates :title, presence: true
  validates :imdb_id, format: { with: IMDB_ID_FORMAT }, allow_nil: true

  # Most popular first; the id breaks ties so pagination stays stable.
  scope :by_popularity, -> { order(popularity: :desc, id: :asc) }
  # Titles currently included (subscription, free or with ads) on one of these main platforms, given by slug,
  # or on their variants. An unknown slug matches nothing.
  scope :available_on, lambda { |platform_slugs|
    main_ids = Platform.mains.with_slugs(platform_slugs).select(:id)
    where(id: Availability.current.included.on_main_platforms(main_ids).select(:title_id))
  }

  # Ratings known for the title, IMDb first (TitleSource::SOURCES order). Preload `title_sources` when listing titles.
  def ratings
    title_sources.sort_by { |rating| TitleSource::SOURCES.index(rating.source) }
  end

  def poster_url
    "#{POSTER_BASE_URL}#{POSTER_SIZE}#{poster_path}" if poster_path.present?
  end

  def release_year
    release_date&.year
  end

  # Current offers grouped by main platform, included ones first. Preload `current_availabilities: { platform:
  # :main_platform }` when listing titles.
  def platform_offers
    PlatformOffer.from(current_availabilities)
  end
end
