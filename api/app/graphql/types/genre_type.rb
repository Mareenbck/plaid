# frozen_string_literal: true

module Types
  class GenreType < Types::BaseObject
    graphql_name "Genre"
    description "A TMDB genre, named in French."

    field :id, ID, null: false
    field :name, String, null: false
  end
end
