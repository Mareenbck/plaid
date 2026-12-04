# frozen_string_literal: true

module Types
  class QueryType < Types::BaseObject
    field :ping, String, null: false,
      description: "Health check returning \"pong\", used to verify the API is reachable."

    def ping
      "pong"
    end
  end
end
