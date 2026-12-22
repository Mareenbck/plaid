# frozen_string_literal: true

module Types
  class JobRunStatusType < Types::BaseEnum
    graphql_name "JobRunStatus"
    description "What became of a job run."

    value "SUCCEEDED", "Finished without error.", value: "succeeded"
    value "FAILED", "Stopped on an error.", value: "failed"
    value "RUNNING", "Running now.", value: "running"
    value "WAITING", "Enqueued, not started yet.", value: "waiting"
  end
end
