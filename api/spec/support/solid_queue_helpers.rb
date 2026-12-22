# Builds Solid Queue records (queue database) as the scheduler and the workers leave them.
module SolidQueueHelpers
  def create_recurring_task(key, class_name: "SyncTmdbJob", schedule: "every day at 4am Europe/Paris", description: nil)
    SolidQueue::RecurringTask.create!(key: key, class_name: class_name, schedule: schedule, description: description)
  end

  # A run of `task` due at `run_at`, left in `state`: :succeeded, :failed, :running or :waiting.
  def record_run(task, run_at:, state:, finished_at: nil, error: [ "RuntimeError", "boom" ])
    job = SolidQueue::Job.create!(class_name: task.class_name, queue_name: "default", arguments: {}, scheduled_at: run_at)
    SolidQueue::RecurringExecution.create!(job: job, task_key: task.key, run_at: run_at)
    job.ready_execution&.destroy! unless state == :waiting
    case state
    when :succeeded then job.update!(finished_at: finished_at)
    when :failed then fail_job(job, at: finished_at, error: error)
    when :running then SolidQueue::ClaimedExecution.create!(job: job, process: worker_process, created_at: run_at)
    end
    job
  end

  def worker_process
    @worker_process ||= SolidQueue::Process.create!(kind: "Worker", name: "worker-test", pid: 1, hostname: "test",
      last_heartbeat_at: Time.current)
  end

  def fail_job(job, at:, error: [ "RuntimeError", "boom" ])
    exception_class, message = error
    SolidQueue::FailedExecution.create!(job: job, created_at: at,
      error: { exception_class: exception_class, message: message, backtrace: [ "app/jobs/sync_tmdb_job.rb:1" ] })
  end
end

RSpec.configure { |config| config.include SolidQueueHelpers }
