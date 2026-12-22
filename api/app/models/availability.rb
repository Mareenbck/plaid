# A period during which a title is offered on a platform (the real variant, e.g. "Netflix Standard with Ads")
# in a region, with one kind of offer. `available_until` stays empty while the title is still there.
# Dates are the sync days when the arrival or the departure was seen: TMDB does not announce them.
class Availability < ApplicationRecord
  # TMDB's offer types. Plaid is about what is included in a subscription, free or with ads;
  # rent and buy are kept but shown apart.
  OFFER_TYPES = %w[flatrate free ads rent buy].freeze
  INCLUDED_OFFER_TYPES = %w[flatrate free ads].freeze

  enum :offer_type, OFFER_TYPES.index_by(&:itself), validate: true

  belongs_to :title
  belongs_to :platform

  validates :region, presence: true
  validates :available_from, presence: true
  validate :period_is_in_order

  # The one place that says a variant counts for its main platform (Platform#main is the same rule on loaded records).
  MAIN_PLATFORM_ID = Arel.sql("COALESCE(platforms.main_platform_id, platforms.id)")

  scope :current, -> { where(available_until: nil) }
  scope :included, -> { where(offer_type: INCLUDED_OFFER_TYPES) }
  # On these main platforms, directly or through one of their variants. `main_platform_ids`: ids or a relation.
  scope :on_main_platforms, lambda { |main_platform_ids|
    ids = main_platform_ids.respond_to?(:arel) ? main_platform_ids.arel : Array(main_platform_ids)
    joins(:platform).where(MAIN_PLATFORM_ID.in(ids))
  }

  # Ids of the main platforms of these availabilities, as a subquery.
  def self.main_platform_ids
    joins(:platform).select(MAIN_PLATFORM_ID)
  end

  def included?
    INCLUDED_OFFER_TYPES.include?(offer_type)
  end

  private

  def period_is_in_order
    errors.add(:available_until, "must not be before available_from") if available_until && available_from && available_until < available_from
  end
end
