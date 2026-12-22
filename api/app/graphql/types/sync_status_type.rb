# frozen_string_literal: true

module Types
  class SyncStatusType < Types::BaseObject
    graphql_name "SyncStatus"
    description "Health of the background jobs that feed the catalogue."

    field :recurring_jobs, [ Types::RecurringJobType ], null: false
    field :history_days, Integer, null: false, description: "Days a finished run stays visible: older ones are deleted."
    field :recent_failures, [ Types::JobFailureType ], null: false, description: "Most recent first, at most 10."
    field :omdb_quota, Types::ApiQuotaType, null: false
    field :catalog, Types::CatalogVolumesType, null: false
  end
end
