# frozen_string_literal: true

module Types
  class RatingType < Types::BaseObject
    graphql_name "Rating"
    description "A rating of a title from one source."

    field :source, Types::RatingSourceType, null: false
    field :score, Float, null: false, description: "Rating on a 0-100 scale: IMDb 8.8/10 gives 88, Rotten Tomatoes 86% gives 86."
    # graphql-ruby already has a `raw_value` method on objects.
    field :raw_value, String, null: false, resolver_method: :resolve_raw_value,
      description: "Rating as the source wrote it: \"8.8\", \"86%\", \"74\"."
    field :votes_count, Integer, description: "Number of votes, for IMDb and TMDB."

    def resolve_raw_value
      object.raw_value
    end
  end
end
