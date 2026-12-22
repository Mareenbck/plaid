# frozen_string_literal: true

module Types
  class RecurringJobType < Types::BaseObject
    graphql_name "RecurringJob"
    description "A job Solid Queue runs on a schedule (config/recurring.yml)."

    field :key, String, null: false
    field :name, String, null: false, description: "Description from config/recurring.yml, or the job class."
    field :schedule, String, null: false, description: "As written in config/recurring.yml, e.g. \"every day at 4am Europe/Paris\"."
    field :next_run_at, GraphQL::Types::ISO8601DateTime
    field :last_run, Types::JobRunType, description: "Null when it has not run within SyncStatus.historyDays."
    field :late, Boolean, null: false,
      description: "True when the last scheduled run, due more than 10 minutes ago, did not happen (scheduler down, missed night)."
  end
end
