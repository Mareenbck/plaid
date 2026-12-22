require "rails_helper"

RSpec.describe SyncStatus do
  let(:status) { described_class.new }
  let(:now) { Time.zone.local(2026, 12, 22, 10, 0) }

  around { |example| travel_to(now) { example.run } }

  describe "#recurring_jobs" do
    let(:sync) { create_recurring_task("sync_tmdb", description: "Synchro du catalogue TMDB") }

    it "lists the recurring jobs with their schedule and next run" do
      create_recurring_task("enrich_omdb", class_name: "EnrichOmdbJob", schedule: "every day at 5am Europe/Paris")
      sync

      jobs = status.recurring_jobs

      expect(jobs.map(&:key)).to eq(%w[enrich_omdb sync_tmdb])
      expect(jobs.last).to have_attributes(name: "Synchro du catalogue TMDB", schedule: "every day at 4am Europe/Paris",
        next_run_at: Time.zone.local(2026, 12, 23, 4, 0), last_run: nil, late: false)
    end

    it "names a job without description after its class, or its key for a command" do
      create_recurring_task("enrich_omdb", class_name: "EnrichOmdbJob")
      SolidQueue::RecurringTask.create!(key: "clear_jobs", command: "SolidQueue::Job.clear_finished_in_batches", schedule: "every hour")

      expect(status.recurring_jobs.map(&:name)).to eq(%w[clear_jobs EnrichOmdbJob])
    end

    it "gives the date, duration and success of the last run" do
      record_run(sync, run_at: now - 2.days, state: :failed, finished_at: now - 2.days + 1.minute)
      record_run(sync, run_at: now - 6.hours, state: :succeeded, finished_at: now - 6.hours + 12.minutes)

      expect(status.recurring_jobs.sole.last_run).to have_attributes(
        status: "succeeded", started_at: now - 6.hours, finished_at: now - 6.hours + 12.minutes, duration_seconds: 720, error: nil
      )
    end

    it "gives the error of a failed last run" do
      record_run(sync, run_at: now - 6.hours, state: :failed, finished_at: now - 6.hours + 30.seconds,
        error: [ "SyncTmdbJob::TooManyFailures", "5 titles failed in a row" ])

      expect(status.recurring_jobs.sole.last_run).to have_attributes(
        status: "failed", finished_at: now - 6.hours + 30.seconds, duration_seconds: 30,
        error: "SyncTmdbJob::TooManyFailures: 5 titles failed in a row"
      )
    end

    it "shows a run in progress" do
      record_run(sync, run_at: now - 5.minutes, state: :running)

      expect(status.recurring_jobs.sole.last_run).to have_attributes(status: "running", started_at: now - 5.minutes,
        finished_at: nil, duration_seconds: nil)
    end

    it "shows a run not started yet" do
      record_run(sync, run_at: now - 1.minute, state: :waiting)

      expect(status.recurring_jobs.sole.last_run).to have_attributes(status: "waiting", started_at: nil)
    end

    it "keeps each job's own last run" do
      omdb = create_recurring_task("enrich_omdb", class_name: "EnrichOmdbJob")
      record_run(sync, run_at: now - 6.hours, state: :succeeded, finished_at: now - 5.hours)
      record_run(omdb, run_at: now - 5.hours, state: :failed, finished_at: now - 5.hours)

      expect(status.recurring_jobs.to_h { |job| [ job.key, job.last_run.status ] }).to eq(
        "enrich_omdb" => "failed", "sync_tmdb" => "succeeded"
      )
    end

    it "reads Solid Queue's tables in a fixed number of queries" do
      record_run(sync, run_at: now - 6.hours, state: :succeeded, finished_at: now - 5.hours)
      queries = count_queries { status.recurring_jobs }
      3.times do |index|
        task = create_recurring_task("job_#{index}", class_name: "EnrichOmdbJob")
        record_run(task, run_at: now - 1.hour, state: :failed, finished_at: now)
      end

      expect(count_queries { described_class.new.recurring_jobs }).to eq(queries)
    end
  end

  describe "late jobs" do
    # Due every day at 4am; it is 10am.
    let(:sync) do
      create_recurring_task("sync_tmdb").tap { |task| task.update_column(:created_at, now - 30.days) }
    end

    def late?
      described_class.new.recurring_jobs.sole.late
    end

    it "is not late when today's run happened" do
      record_run(sync, run_at: Time.zone.local(2026, 12, 22, 4, 0), state: :succeeded, finished_at: now - 5.hours)

      expect(late?).to be(false)
    end

    it "is late when today's run is missing, even if the previous one succeeded" do
      record_run(sync, run_at: Time.zone.local(2026, 12, 21, 4, 0), state: :succeeded, finished_at: now - 29.hours)

      expect(late?).to be(true)
      expect(described_class.new.recurring_jobs.sole.last_run.status).to eq("succeeded")
    end

    it "is late when it has no run at all" do
      sync

      expect(late?).to be(true)
    end

    it "leaves 10 minutes for the run to show up" do
      record_run(sync, run_at: Time.zone.local(2026, 12, 21, 4, 0), state: :succeeded, finished_at: now - 29.hours)

      travel_to Time.zone.local(2026, 12, 22, 4, 9)
      expect(late?).to be(false)
      travel_to Time.zone.local(2026, 12, 22, 4, 11)
      expect(late?).to be(true)
    end

    it "is not late when the task was added after its last due time (just deployed)" do
      create_recurring_task("sync_tmdb").update_column(:created_at, now - 1.hour)

      expect(late?).to be(false)
    end
  end

  describe "#history_days" do
    it "gives how long finished runs are kept, from Solid Queue's configuration" do
      expect(status.history_days).to eq(8)

      allow(SolidQueue).to receive(:clear_finished_jobs_after).and_return(3.days)
      expect(status.history_days).to eq(3)
    end
  end

  describe "#recent_failures" do
    it "lists the failed jobs, most recent first, with their error and date" do
      task = create_recurring_task("sync_tmdb")
      record_run(task, run_at: now - 2.days, state: :failed, finished_at: now - 2.days, error: [ "TmdbClient::Error", "TMDB down" ])
      record_run(task, run_at: now - 1.day, state: :failed, finished_at: now - 1.day,
        error: [ "OmdbClient::AuthenticationError", "OMDb rejected the key" ])

      expect(status.recent_failures.map(&:to_h)).to eq([
        { job_class: "SyncTmdbJob", failed_at: now - 1.day, error: "OmdbClient::AuthenticationError: OMDb rejected the key" },
        { job_class: "SyncTmdbJob", failed_at: now - 2.days, error: "TmdbClient::Error: TMDB down" }
      ])
    end

    it "keeps the 10 most recent" do
      task = create_recurring_task("sync_tmdb")
      12.times { |index| record_run(task, run_at: now - index.hours, state: :failed, finished_at: now - index.hours) }

      expect(status.recent_failures.map(&:failed_at)).to eq(Array.new(10) { |index| now - index.hours })
    end

    it "shortens a very long message" do
      task = create_recurring_task("sync_tmdb")
      record_run(task, run_at: now, state: :failed, finished_at: now, error: [ "RuntimeError", "x" * 2000 ])

      expect(status.recent_failures.sole.error.length).to eq(500)
    end

    it "is empty when nothing failed" do
      expect(status.recent_failures).to eq([])
    end
  end

  describe "#omdb_quota" do
    it "gives today's OMDb requests against the daily budget" do
      ApiUsage.create!(provider: "omdb", day: Date.current, requests_count: 412)
      ApiUsage.create!(provider: "omdb", day: Date.current - 1, requests_count: 900)

      expect(status.omdb_quota).to have_attributes(used: 412, limit: 900)
    end

    it "is 0 before the first request of the day" do
      expect(status.omdb_quota.used).to eq(0)
    end
  end

  describe "#catalog" do
    it "counts films, series, main platforms and ratings per source" do
      matrix = create_title(kind: "movie")
      create_title(kind: "movie")
      create_title(kind: "series")
      netflix = create_platform(8, "Netflix")
      create_platform(1796, "Netflix Standard with Ads", main_platform: netflix)
      TitleSource.record(matrix, %w[imdb tmdb], { "imdb" => { raw_value: "8.7", score: 87.0 }, "tmdb" => { raw_value: "8.3", score: 83.0 } },
        fetched_at: now)

      catalog = status.catalog

      expect(catalog).to have_attributes(movies: 2, series: 1, platforms: 1)
      expect(catalog.ratings.to_h { |rating| [ rating.source, rating.count ] }).to eq(
        "imdb" => 1, "rotten_tomatoes" => 0, "metacritic" => 0, "tmdb" => 1
      )
    end
  end
end
