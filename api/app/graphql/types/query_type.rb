# frozen_string_literal: true

module Types
  class QueryType < Types::BaseObject
    field :ping, String, null: false,
      description: "Health check returning \"pong\", used to verify the API is reachable."

    field :titles, Types::TitleType.connection_type, null: false,
      description: "Catalogue titles, most popular first." do
      argument :kind, Types::TitleKindType, required: false, description: "Only films or only series."
      argument :platform_slugs, [ String ], required: false,
        description: "Only titles included (subscription, free or with ads) on one of these platforms, given by slug, variants included."
    end

    field :platforms, [ Types::PlatformType ], null: false,
      description: "Main platforms with at least one title included now, in TMDB's order for France."

    field :sync_status, Types::SyncStatusType, null: false,
      description: "Health of the background jobs. Admin only: send the admin password in the X-Admin-Password header."

    def ping
      "pong"
    end

    def titles(kind: nil, platform_slugs: nil)
      scope = Title.by_popularity.includes(:genres, :title_sources, current_availabilities: { platform: :main_platform })
      scope = scope.where(kind: kind) if kind
      scope = scope.available_on(platform_slugs) if platform_slugs.present?
      scope
    end

    def platforms
      Platform.with_included_titles.by_display_priority
    end

    def sync_status
      raise GraphQL::ExecutionError.new("Admin password missing or wrong", extensions: { code: "FORBIDDEN" }) unless context[:admin]

      SyncStatus.new
    end
  end
end
