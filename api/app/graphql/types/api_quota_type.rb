# frozen_string_literal: true

module Types
  class ApiQuotaType < Types::BaseObject
    graphql_name "ApiQuota"
    description "Requests made today to a rate-limited API, against our daily budget."

    field :used, Integer, null: false
    field :limit, Integer, null: false
  end
end
