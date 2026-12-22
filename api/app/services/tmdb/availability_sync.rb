module Tmdb
  # Records where a title can be watched in France, from the "watch/providers" part of its TMDB details
  # (JustWatch data), and dates the changes since the previous sync:
  # - an offer seen for the first time opens an availability from the sync day;
  # - an open availability missing from the response is closed on the sync day (TMDB does not announce departures);
  # - an offer that comes back opens a new availability.
  # Availabilities are kept per real provider: a move from "Netflix" to "Netflix Standard with Ads" closes one and
  # opens the other, but the title stays on Netflix for the interface (see PlatformOffer).
  class AvailabilitySync
    REGION = "FR".freeze

    def initialize(logger: Rails.logger)
      @logger = logger
      @reported_unknown_ids = Set.new
    end

    def call(title, details, synced_on:)
      # No "watch/providers" part at all: TMDB did not send it, which says nothing about where the title is.
      # Only an answer without France means the title has left.
      unless details.key?("watch/providers")
        @logger.warn("[Tmdb::AvailabilitySync] #{title.kind} #{title.tmdb_id}: no watch/providers in the response, availabilities left as they are")
        return
      end

      offers = offers(details)
      platforms = sync_platforms(offers.map(&:first))
      seen = offers.to_set { |provider, offer_type| [ platforms.fetch(provider.fetch("provider_id")).id, offer_type ] }
      open = title.availabilities.current.where(region: REGION).to_a

      close(open.reject { |availability| seen.include?([ availability.platform_id, availability.offer_type ]) }, synced_on)
      open_new(title, seen - open.map { |availability| [ availability.platform_id, availability.offer_type ] }, synced_on)
    end

    # The title is gone from TMDB: it has left every platform on the sync day.
    def close_all(title, synced_on:)
      close(title.availabilities.current.where(region: REGION).to_a, synced_on)
    end

    private

    # [[provider, offer_type], ...] for France. TMDB also sends a "link" to its page, which is not an offer.
    def offers(details)
      by_offer_type = details.dig("watch/providers", "results", REGION) || {}
      Availability::OFFER_TYPES.flat_map do |offer_type|
        Array(by_offer_type[offer_type]).map { |provider| [ provider, offer_type ] }
      end
    end

    def close(availabilities, synced_on)
      Availability.where(id: availabilities.map(&:id)).update_all(available_until: synced_on, updated_at: Time.current) if availabilities.any?
    end

    def open_new(title, platform_offers, synced_on)
      return if platform_offers.empty?

      now = Time.current
      Availability.insert_all(platform_offers.map do |platform_id, offer_type|
        { title_id: title.id, platform_id: platform_id, region: REGION, offer_type: offer_type,
          available_from: synced_on, created_at: now, updated_at: now }
      end)
    end

    # Creates or refreshes the providers, ties variants to their main platform and returns them by TMDB provider id.
    def sync_platforms(providers)
      rows = providers.map { |provider| platform_row(provider) }.uniq { |row| row[:tmdb_provider_id] }
      return {} if rows.empty?

      upsert_platforms(rows)
      ids = rows.pluck(:tmdb_provider_id)
      main_ids = ids.filter_map { |id| PlatformVariants.main_provider_id(id) }.uniq
      create_missing_mains(main_ids)

      platforms = Platform.where(tmdb_provider_id: ids + main_ids).index_by(&:tmdb_provider_id)
      ids.each { |id| link_to_main(platforms.fetch(id), platforms[PlatformVariants.main_provider_id(id)]) }
      report_unknown(rows)
      platforms
    end

    # The slug is only set on creation: a renamed platform keeps its URLs.
    def upsert_platforms(rows)
      slugs = Platform.where(tmdb_provider_id: rows.pluck(:tmdb_provider_id)).pluck(:tmdb_provider_id, :slug).to_h
      slugs.merge!(new_slugs(rows.reject { |row| slugs.key?(row[:tmdb_provider_id]) }))
      Platform.upsert_all(rows.map { |row| row.merge(slug: slugs.fetch(row[:tmdb_provider_id])) },
        unique_by: :tmdb_provider_id, update_only: %i[name logo_path display_priority])
    end

    # Slug from the name; on the rare clash with another platform, the TMDB id makes it unique.
    def new_slugs(rows)
      taken = Platform.pluck(:slug).to_set
      rows.to_h do |row|
        slug = Platform.slug_for(row[:name])
        slug = "#{slug}-#{row[:tmdb_provider_id]}" if slug.blank? || taken.include?(slug)
        taken << slug
        [ row[:tmdb_provider_id], slug ]
      end
    end

    # TMDB names sometimes carry stray spaces ("INA  madelen", "Cine+ OCS Amazon Channel ").
    def platform_row(provider)
      {
        tmdb_provider_id: provider.fetch("provider_id"),
        name: provider.fetch("provider_name").squish,
        logo_path: provider["logo_path"].presence,
        display_priority: provider["display_priority"]
      }
    end

    # A variant can show up on a title before its main platform does: create the main one from the list,
    # its logo comes with the first title that carries it.
    def create_missing_mains(main_ids)
      missing = main_ids - Platform.where(tmdb_provider_id: main_ids).pluck(:tmdb_provider_id)
      return if missing.empty?

      rows = missing.map { |id| { tmdb_provider_id: id, name: PlatformVariants.main_name(id) } }
      slugs = new_slugs(rows)
      Platform.insert_all(rows.map { |row| row.merge(slug: slugs.fetch(row[:tmdb_provider_id])) })
    end

    def link_to_main(platform, main)
      platform.update!(main_platform: main) if platform.main_platform_id != main&.id
    end

    def report_unknown(rows)
      rows.each do |row|
        id = row[:tmdb_provider_id]
        next if PlatformVariants.known?(id) || @reported_unknown_ids.include?(id)

        @reported_unknown_ids << id
        @logger.warn("[Tmdb::AvailabilitySync] unknown platform #{id} #{row[:name].inspect}: kept as a main platform, " \
                     "classify it in Tmdb::PlatformVariants")
      end
    end
  end
end
