# What a title offers on one main platform, all variants together: one Netflix entry even when TMDB lists
# both "Netflix" and "Netflix Standard with Ads". Built from the title's current availabilities.
PlatformOffer = Data.define(:platform, :offer_types, :available_from) do
  def self.from(availabilities)
    availabilities.group_by { |availability| availability.platform.main }.map do |platform, group|
      offer_types = Availability::OFFER_TYPES & group.map(&:offer_type)
      new(platform: platform, offer_types: offer_types, available_from: group.map(&:available_from).min)
    end.sort_by(&:sort_key)
  end

  def included?
    offer_types.intersect?(Availability::INCLUDED_OFFER_TYPES)
  end

  # Included offers first, then in TMDB's order for France.
  def sort_key
    [ included? ? 0 : 1, platform.display_priority || Float::INFINITY, platform.name ]
  end
end
