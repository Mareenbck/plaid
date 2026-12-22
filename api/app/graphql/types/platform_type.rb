# frozen_string_literal: true

module Types
  class PlatformType < Types::BaseObject
    graphql_name "Platform"
    description "A main streaming platform in France (its variants, such as plans with ads or Amazon channels, included)."

    field :id, ID, null: false
    field :name, String, null: false
    field :slug, String, null: false, description: "Readable id for URLs, e.g. \"canal-plus\"; kept when the platform is renamed."
    field :featured, Boolean, null: false, method: :featured?,
      description: "True for the well-known platforms shown first in the filter (Netflix, Canal+…)."
    field :logo_url, String, description: "Logo URL on the TMDB image CDN, null when TMDB has none."
  end
end
