# frozen_string_literal: true

module Types
  class JobFailureType < Types::BaseObject
    graphql_name "JobFailure"
    description "A job that stopped on an error and was neither retried nor discarded."

    field :job_class, String, null: false
    field :failed_at, GraphQL::Types::ISO8601DateTime, null: false
    field :error, String, null: false, description: "Exception and message, without the backtrace."
  end
end
