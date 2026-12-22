# frozen_string_literal: true

module Types
  class RatingSourceType < Types::BaseEnum
    graphql_name "RatingSource"
    description "Where a rating comes from."

    value "IMDB", "IMDb users, out of 10.", value: "imdb"
    value "ROTTEN_TOMATOES", "Rotten Tomatoes critics, in percent. Films only.", value: "rotten_tomatoes"
    value "METACRITIC", "Metacritic critics, out of 100. Films only.", value: "metacritic"
    value "TMDB", "TMDB users, out of 10.", value: "tmdb"
  end
end
