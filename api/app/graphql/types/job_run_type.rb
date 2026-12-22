# frozen_string_literal: true

module Types
  class JobRunType < Types::BaseObject
    graphql_name "JobRun"
    description "One run of a recurring job."

    field :status, Types::JobRunStatusType, null: false
    field :started_at, GraphQL::Types::ISO8601DateTime, description: "When the run was due (it starts at once unless another run holds it)."
    field :finished_at, GraphQL::Types::ISO8601DateTime, description: "When it succeeded or failed."
    field :duration_seconds, Integer
    field :error, String, description: "Exception and message of a failed run."
  end
end
