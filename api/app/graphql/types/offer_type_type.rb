# frozen_string_literal: true

module Types
  class OfferTypeType < Types::BaseEnum
    graphql_name "OfferType"
    description "How a title is offered on a platform."

    value "SUBSCRIPTION", "Included in a subscription.", value: "flatrate"
    value "FREE", "Free.", value: "free"
    value "ADS", "Free with ads.", value: "ads"
    value "RENT", "To rent.", value: "rent"
    value "BUY", "To buy.", value: "buy"
  end
end
