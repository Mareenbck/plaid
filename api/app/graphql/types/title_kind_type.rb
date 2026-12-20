# frozen_string_literal: true

module Types
  class TitleKindType < Types::BaseEnum
    graphql_name "TitleKind"
    description "Whether a title is a film or a series."

    value "MOVIE", "A film.", value: "movie"
    value "SERIES", "A series (rated as a whole, not per season).", value: "series"
  end
end
