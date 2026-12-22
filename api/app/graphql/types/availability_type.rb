# frozen_string_literal: true

module Types
  class AvailabilityType < Types::BaseObject
    graphql_name "Availability"
    description "Where a title can be watched now in France: one entry per main platform, all its variants together."

    field :platform, Types::PlatformType, null: false
    field :offer_types, [ Types::OfferTypeType ], null: false, description: "Current offers, subscription first."
    field :included, Boolean, null: false, method: :included?,
      description: "True when the title is included in a subscription, free or with ads, and not only to rent or buy."
    field :available_from, GraphQL::Types::ISO8601Date, null: false,
      description: "Day the title was first seen on this platform since it last arrived (a sync day, not an announced date)."
  end
end
