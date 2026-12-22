module Tmdb
  # TMDB lists one platform under several providers: a plan ("Netflix Standard with Ads"), or the same catalogue
  # sold through another store ("HBO Max Amazon Channel"). This list, kept by hand (spike 1.0), ties each variant
  # to its main platform by TMDB provider id. Never guessed from the names: "Apple TV" (subscription) and
  # "Apple TV Store" (rent and buy) are two different services.
  #
  # A provider in neither list is unknown: it is kept as a main platform and logged at each sync, to be classified here.
  module PlatformVariants
    # TMDB provider id => name, for every platform known to be a main one in France (December 2026).
    MAIN_PLATFORMS = {
      2 => "Apple TV Store",
      8 => "Netflix",
      10 => "Amazon Video",
      11 => "MUBI",
      35 => "Rakuten TV",
      58 => "Canal VOD",
      61 => "Orange VOD",
      119 => "Amazon Prime Video",
      147 => "M6+",
      192 => "YouTube",
      193 => "SFR Play",
      223 => "Hayu",
      234 => "Arte",
      283 => "Crunchyroll",
      310 => "LaCinetek",
      337 => "Disney Plus",
      350 => "Apple TV",
      381 => "Canal+",
      389 => "Sooner",
      415 => "Animation Digital Network",
      531 => "Paramount Plus",
      538 => "Plex",
      588 => "MGM Amazon Channel",
      685 => "Cine+ OCS Amazon Channel",
      1715 => "Shahid VIP",
      1754 => "TF1+",
      1889 => "Universal+ Amazon Channel",
      1899 => "HBO Max",
      1967 => "Molotov TV",
      2286 => "VIVA by videofutur",
      2307 => "Premiere Max",
      2315 => "Adultswim Amazon Channel",
      2358 => "Lionsgate+ Amazon Channel",
      2535 => "France TV Amazon Channel",
      2558 => "Gullimax Amazon Channel",
      2601 => "Pathé Home",
      2615 => "TFOU Max Amazon Channel",
      2670 => "Novo 19",
      2671 => "ARTE VOD",
      2744 => "INA madelen",
      2745 => "Sony Pictures Core Amazon Channel",
      2784 => "JustWatch TV Store",
      2872 => "AB1 Amazon Channel",
      2876 => "Mangas Amazon Channel",
      2882 => "Kidjo TV Amazon Channel"
    }.freeze

    # Variant TMDB provider id => TMDB provider id of its main platform.
    VARIANTS = {
      1796 => 8,    # Netflix Standard with Ads
      2100 => 119,  # Amazon Prime Video with Ads
      1825 => 1899, # HBO Max Amazon Channel
      2303 => 531,  # Paramount Plus Premium
      1853 => 531,  # Paramount Plus Apple TV channel
      582 => 531,   # Paramount+ Amazon Channel
      345 => 381,   # Canal+ Séries
      1968 => 283,  # Crunchyroll Amazon Channel
      2173 => 415,  # Anime Digital Network Amazon Channel
      201 => 11,    # MUBI Amazon Channel
      1737 => 2744, # INA madelen Amazon Channel
      2883 => 310,  # LaCinetek Amazon Channel
      2243 => 350   # Apple TV Amazon Channel
    }.freeze

    # The well-known main platforms the catalogue filter shows first; the others stay one click away.
    FEATURED_PROVIDER_IDS = [
      8,    # Netflix
      119,  # Amazon Prime Video
      337,  # Disney Plus
      381,  # Canal+
      1899, # HBO Max
      350,  # Apple TV
      531,  # Paramount Plus
      1754, # TF1+
      147,  # M6+
      234,  # Arte
      283,  # Crunchyroll
      415,  # Animation Digital Network
      11    # MUBI
    ].freeze

    module_function

    def featured?(provider_id)
      FEATURED_PROVIDER_IDS.include?(provider_id)
    end

    # nil for a main platform (known or not).
    def main_provider_id(provider_id)
      VARIANTS[provider_id]
    end

    def main_name(provider_id)
      MAIN_PLATFORMS.fetch(provider_id)
    end

    def known?(provider_id)
      MAIN_PLATFORMS.key?(provider_id) || VARIANTS.key?(provider_id)
    end
  end
end
