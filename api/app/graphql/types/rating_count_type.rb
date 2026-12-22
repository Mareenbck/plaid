# frozen_string_literal: true

module Types
  class RatingCountType < Types::BaseObject
    graphql_name "RatingCount"
    description "Number of titles rated by a source."

    field :source, Types::RatingSourceType, null: false
    field :count, Integer, null: false
  end
end
