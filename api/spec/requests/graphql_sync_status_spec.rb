require "rails_helper"

RSpec.describe "GraphQL syncStatus query", type: :request do
  let(:password) { "test-admin-password" }
  let(:now) { Time.zone.local(2026, 12, 22, 10, 0) }
  let(:query) do
    <<~GRAPHQL
      query SyncStatus {
        syncStatus {
          historyDays
          recurringJobs { key name schedule nextRunAt late lastRun { status startedAt finishedAt durationSeconds error } }
          recentFailures { jobClass failedAt error }
          omdbQuota { used limit }
          catalog { movies series platforms ratings { source count } }
        }
      }
    GRAPHQL
  end

  around { |example| travel_to(now) { example.run } }

  before do
    allow(Rails.application.credentials).to receive(:dig).and_call_original
    allow(Rails.application.credentials).to receive(:dig).with(:admin, :password).and_return(password)
  end

  def fetch_sync_status(admin_password: nil)
    headers = admin_password ? { "X-Admin-Password" => admin_password } : {}
    post "/graphql", params: { query: query }, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    response.parsed_body
  end

  describe "access" do
    before do
      ApiUsage.create!(provider: "omdb", day: Date.current, requests_count: 412)
      create_title
    end

    it "is refused without the admin password, with no data" do
      body = fetch_sync_status

      expect(body["data"]).to be_nil
      expect(body["errors"].sole).to include("message" => "Admin password missing or wrong", "extensions" => { "code" => "FORBIDDEN" })
    end

    it "is refused with a wrong password" do
      body = fetch_sync_status(admin_password: "wrong")

      expect(body["data"]).to be_nil
      expect(body.dig("errors", 0, "extensions", "code")).to eq("FORBIDDEN")
    end

    it "is refused to everyone when no admin password is set" do
      allow(Rails.application.credentials).to receive(:dig).with(:admin, :password).and_return(nil)

      expect(fetch_sync_status(admin_password: "")["data"]).to be_nil
    end

    it "leaves the public queries open" do
      post "/graphql", params: { query: "{ ping }" }, as: :json

      expect(response.parsed_body).to eq("data" => { "ping" => "pong" })
    end
  end

  describe "attempts limit" do
    # Rails.cache is a null store in tests: count in memory for these examples.
    let(:attempts) { ActiveSupport::Cache::MemoryStore.new }

    before do
      allow(Rails.cache).to receive(:increment) { |*args, **options| attempts.increment(*args, **options) }
    end

    def send_password(value)
      post "/graphql", params: { query: "{ syncStatus { omdbQuota { used } } }" },
        headers: { "X-Admin-Password" => value }, as: :json
      response.status
    end

    it "answers 429 after 10 requests sending a password in a minute" do
      statuses = Array.new(11) { |index| send_password("guess-#{index}") }

      expect(statuses.first(10)).to all(eq(200))
      expect(statuses.last).to eq(429)
    end

    it "counts the right password too, and lets it in again after a minute" do
      10.times { send_password("guess") }

      expect(send_password(password)).to eq(429)
      travel 61.seconds
      expect(send_password(password)).to eq(200)
      expect(response.parsed_body.dig("data", "syncStatus")).to be_present
    end

    it "never limits the public queries" do
      11.times { send_password("guess") }

      post "/graphql", params: { query: "{ ping }" }, as: :json

      expect(response).to have_http_status(:ok)
    end
  end

  describe "with the admin password" do
    it "gives the recurring jobs, recent failures, OMDb quota and catalogue volumes" do
      task = create_recurring_task("sync_tmdb", description: "Synchro du catalogue TMDB")
      record_run(task, run_at: now - 2.days, state: :failed, finished_at: now - 2.days + 1.minute,
        error: [ "TmdbClient::Error", "TMDB down" ])
      record_run(task, run_at: now - 6.hours, state: :succeeded, finished_at: now - 6.hours + 12.minutes)
      ApiUsage.create!(provider: "omdb", day: Date.current, requests_count: 412)
      create_title(kind: "series")

      status = fetch_sync_status(admin_password: password).dig("data", "syncStatus")

      expect(status["recurringJobs"]).to eq([ {
        "key" => "sync_tmdb", "name" => "Synchro du catalogue TMDB", "schedule" => "every day at 4am Europe/Paris",
        "nextRunAt" => "2026-12-23T04:00:00+01:00", "late" => false,
        "lastRun" => { "status" => "SUCCEEDED", "startedAt" => "2026-12-22T04:00:00+01:00",
                       "finishedAt" => "2026-12-22T04:12:00+01:00", "durationSeconds" => 720, "error" => nil }
      } ])
      expect(status["recentFailures"]).to eq([
        { "jobClass" => "SyncTmdbJob", "failedAt" => "2026-12-20T10:01:00+01:00", "error" => "TmdbClient::Error: TMDB down" }
      ])
      expect(status["omdbQuota"]).to eq("used" => 412, "limit" => 900)
      expect(status["historyDays"]).to eq(8)
      expect(status["catalog"]).to include("movies" => 0, "series" => 1, "platforms" => 0)
      expect(status.dig("catalog", "ratings").pluck("source")).to eq(%w[IMDB ROTTEN_TOMATOES METACRITIC TMDB])
    end
  end
end
