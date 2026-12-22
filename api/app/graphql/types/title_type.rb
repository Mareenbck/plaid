# frozen_string_literal: true

module Types
  class TitleType < Types::BaseObject
    graphql_name "Title"
    description "A film or a series available in France."

    field :id, ID, null: false
    field :kind, Types::TitleKindType, null: false
    field :title, String, null: false, description: "Title in French when TMDB has one."
    field :original_title, String
    field :release_year, Integer, description: "Release year (first air year for a series)."
    field :overview, String
    field :poster_url, String, description: "Poster image URL on the TMDB image CDN, null when there is none."
    field :genres, [ Types::GenreType ], null: false, description: "Genres in TMDB order: the first one is the main genre."
    field :availabilities, [ Types::AvailabilityType ], null: false, method: :platform_offers,
      description: "Where to watch it now in France, one entry per main platform: included offers first, then TMDB's order."
  end
end
