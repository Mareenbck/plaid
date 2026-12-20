# frozen_string_literal: true

module Types
  class QueryType < Types::BaseObject
    field :ping, String, null: false,
      description: "Health check returning \"pong\", used to verify the API is reachable."

    field :titles, Types::TitleType.connection_type, null: false,
      description: "Catalogue titles, most popular first." do
      argument :kind, Types::TitleKindType, required: false, description: "Only films or only series."
    end

    def ping
      "pong"
    end

    def titles(kind: nil)
      scope = Title.by_popularity.includes(:genres)
      kind ? scope.where(kind: kind) : scope
    end
  end
end
