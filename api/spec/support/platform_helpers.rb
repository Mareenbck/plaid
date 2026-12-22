# Builds platforms, availabilities and TMDB "watch/providers" payloads in specs.
module PlatformHelpers
  def create_platform(tmdb_provider_id, name, **attributes)
    Platform.create!(tmdb_provider_id: tmdb_provider_id, name: name, slug: Platform.slug_for(name), **attributes)
  end

  def make_available(title, platform, offer_type: "flatrate", from: Date.new(2026, 12, 1), until_date: nil)
    Availability.create!(title: title, platform: platform, region: "FR", offer_type: offer_type,
      available_from: from, available_until: until_date)
  end

  # The "watch/providers" part of a TMDB details response for France, e.g.
  # watch_providers(flatrate: [ [ 8, "Netflix" ] ], rent: [ [ 2, "Apple TV Store" ] ]).
  def watch_providers(**providers_by_offer_type)
    fr = providers_by_offer_type.to_h do |offer_type, providers|
      [ offer_type.to_s, providers.map.with_index do |(id, name), index|
        { "provider_id" => id, "provider_name" => name, "logo_path" => "/logo-#{id}.jpg", "display_priority" => index }
      end ]
    end
    { "results" => { "FR" => fr.merge("link" => "https://www.themoviedb.org/watch") } }
  end
end

RSpec.configure { |config| config.include PlatformHelpers }
