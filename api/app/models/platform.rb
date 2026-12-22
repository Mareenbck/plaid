# A streaming service, store or channel where titles can be watched in France (a TMDB watch provider, JustWatch data).
# Variants of one platform point to their main platform (see Tmdb::PlatformVariants): the interface only shows
# main platforms, and a main platform stands for its variants.
class Platform < ApplicationRecord
  LOGO_BASE_URL = "https://image.tmdb.org/t/p/w92".freeze

  belongs_to :main_platform, class_name: "Platform", optional: true
  has_many :variants, class_name: "Platform", foreign_key: :main_platform_id, inverse_of: :main_platform,
    dependent: :restrict_with_exception
  has_many :availabilities, dependent: :restrict_with_exception

  validates :tmdb_provider_id, presence: true, uniqueness: true
  validates :name, presence: true
  validates :slug, presence: true, uniqueness: true, format: { with: /\A[a-z0-9]+(-[a-z0-9]+)*\z/ }
  validate :main_platform_is_a_main_one

  scope :mains, -> { where(main_platform_id: nil) }
  # TMDB's order for France, then by name for the platforms TMDB does not rank.
  scope :by_display_priority, -> { order(Arel.sql("display_priority ASC NULLS LAST"), :name, :id) }
  scope :with_slugs, ->(slugs) { where(slug: Array(slugs).map(&:to_s)) }
  # Main platforms with at least one title currently included (subscription, free or with ads), directly or
  # through a variant: the ones worth offering in a filter.
  scope :with_included_titles, lambda {
    platform_ids = Availability.current.included.joins(:platform)
      .select("COALESCE(platforms.main_platform_id, platforms.id)")
    mains.where(id: platform_ids)
  }

  # "Canal+" => "canal-plus", "Pathé Home" => "pathe-home".
  def self.slug_for(name)
    name.gsub("+", " plus ").parameterize
  end

  def main
    main_platform || self
  end

  def featured?
    Tmdb::PlatformVariants.featured?(tmdb_provider_id)
  end

  def logo_url
    "#{LOGO_BASE_URL}#{logo_path}" if logo_path.present?
  end

  private

  def main_platform_is_a_main_one
    return if main_platform.nil?

    errors.add(:main_platform, "must not be itself") if main_platform == self
    errors.add(:main_platform, "must be a main platform, not a variant") if main_platform.main_platform_id.present?
  end
end
