# What the sync status page shows: each recurring job with its last run, the recent failures, today's OMDb quota and
# the catalogue volumes. Jobs are read from Solid Queue's tables (their own database), the rest from ours.
#
# Only runs that went through Solid Queue are seen: `bin/rails tmdb:sync` and `omdb:enrich` run in the shell.
class SyncStatus
  RECENT_FAILURES = 10
  MAX_ERROR_LENGTH = 500
  # A run is due at its scheduled time; past this delay without it, the job is late.
  LATE_AFTER = 10.minutes

  # status: "succeeded", "failed", "running" or "waiting" (enqueued, or held back by a concurrency limit).
  JobRun = Data.define(:status, :started_at, :finished_at, :error) do
    def duration_seconds
      (finished_at - started_at).round if started_at && finished_at
    end
  end
  # late: the last scheduled run did not happen (scheduler down, missed night), whatever the run before it became.
  RecurringJob = Data.define(:key, :name, :schedule, :next_run_at, :last_run, :late)
  Failure = Data.define(:job_class, :failed_at, :error)
  Quota = Data.define(:used, :limit)
  RatingCount = Data.define(:source, :count)
  Catalog = Data.define(:movies, :series, :platforms, :ratings)

  def recurring_jobs
    tasks = SolidQueue::RecurringTask.order(:key).to_a
    last_executions = last_executions(tasks.map(&:key))
    tasks.map do |task|
      execution = last_executions[task.key]
      RecurringJob.new(key: task.key, name: task.description.presence || task.class_name || task.key,
        schedule: task.schedule, next_run_at: next_run_at(task), last_run: execution && run_of(execution),
        late: late?(task, execution))
    end
  end

  # Failures stay until the job is retried or discarded: the most recent first.
  def recent_failures
    SolidQueue::FailedExecution.includes(:job).order(created_at: :desc, id: :desc).limit(RECENT_FAILURES).map do |failure|
      Failure.new(job_class: failure.job.class_name, failed_at: failure.created_at, error: error_of(failure))
    end
  end

  # Days a finished run stays visible (config/application.rb): without a run in that time, the job has not run since.
  def history_days
    SolidQueue.clear_finished_jobs_after.in_days.round
  end

  def omdb_quota
    Quota.new(used: ApiUsage.used(OmdbClient::PROVIDER), limit: OmdbClient::DAILY_BUDGET)
  end

  def catalog
    kinds = Title.group(:kind).count
    ratings = TitleSource.group(:source).count
    Catalog.new(
      movies: kinds.fetch("movie", 0), series: kinds.fetch("series", 0), platforms: Platform.mains.count,
      ratings: TitleSource::SOURCES.map { |source| RatingCount.new(source: source, count: ratings.fetch(source, 0)) }
    )
  end

  private

  # The latest run of each task, with what its job became.
  def last_executions(keys)
    SolidQueue::RecurringExecution.where(task_key: keys)
      .select("DISTINCT ON (task_key) *").order(:task_key, run_at: :desc)
      .includes(job: %i[failed_execution claimed_execution])
      .index_by(&:task_key)
  end

  # The job is enqueued at `run_at`: close enough to its start, as a daily job never waits long.
  def run_of(execution)
    job = execution.job
    if job.finished_at
      JobRun.new(status: "succeeded", started_at: execution.run_at, finished_at: job.finished_at, error: nil)
    elsif (failure = job.failed_execution)
      JobRun.new(status: "failed", started_at: execution.run_at, finished_at: failure.created_at, error: error_of(failure))
    elsif (claim = job.claimed_execution)
      JobRun.new(status: "running", started_at: claim.created_at, finished_at: nil, error: nil)
    else
      JobRun.new(status: "waiting", started_at: nil, finished_at: nil, error: nil)
    end
  end

  # The exception and its message, without the backtrace.
  def error_of(failure)
    "#{failure.exception_class}: #{failure.message}".truncate(MAX_ERROR_LENGTH)
  end

  # Late when the last time the schedule called for, more than LATE_AFTER ago, has no run. A task created after that
  # time (just deployed) could not have run then: it is not late.
  def late?(task, execution)
    due_at = previous_run_at(task)
    return false unless due_at && due_at < LATE_AFTER.ago && due_at > task.created_at

    execution.nil? || execution.run_at < due_at
  end

  def previous_run_at(task)
    task.previous_time.in_time_zone
  rescue StandardError
    nil
  end

  # Solid Queue gives a plain UTC time: in Paris time like every other date.
  def next_run_at(task)
    task.next_time.in_time_zone
  rescue StandardError
    nil
  end
end
