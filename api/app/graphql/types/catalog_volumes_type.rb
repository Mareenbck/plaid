# frozen_string_literal: true

module Types
  class CatalogVolumesType < Types::BaseObject
    graphql_name "CatalogVolumes"
    description "What the catalogue holds."

    field :movies, Integer, null: false
    field :series, Integer, null: false
    field :platforms, Integer, null: false, description: "Main platforms, variants left out."
    field :ratings, [ Types::RatingCountType ], null: false, description: "Titles rated, per source."
  end
end
