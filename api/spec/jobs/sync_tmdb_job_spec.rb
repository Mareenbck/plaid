require "rails_helper"

RSpec.describe SyncTmdbJob do
  let(:matrix) { tmdb_fixture("movie_603") }
  let(:friends) { tmdb_fixture("tv_1668") }
  let(:talk_show) { tmdb_fixture("tv_22980_talk_show") }

  before do
    allow(TmdbClient).to receive(:new).and_return(tmdb_test_client)
    stub_tmdb("/trending/movie/week", body: tmdb_list)
    stub_tmdb("/trending/tv/week", body: tmdb_list)
    stub_tmdb("/discover/movie", body: tmdb_list)
    stub_tmdb("/discover/tv", body: tmdb_list)
  end

  def run_sync
    described_class.perform_now
  end

  describe "first sync" do
    before do
      stub_tmdb("/trending/movie/week", body: tmdb_list(603))
      stub_tmdb("/discover/tv", body: tmdb_list(1668))
      stub_tmdb("/movie/603", body: matrix)
      stub_tmdb("/tv/1668", body: friends)
    end

    it "imports the trending and discovered titles of both kinds, with their IMDb id" do
      result = run_sync

      expect(result.to_h).to include(created: 2, updated: 0, excluded: 0, failed: 0)
      expect(Title.pluck(:kind, :title, :imdb_id)).to contain_exactly(
        [ "movie", "Matrix", "tt0133093" ], [ "series", "Friends", "tt0108778" ]
      )
    end

    it "logs a summary" do
      allow(Rails.logger).to receive(:info)

      run_sync

      expect(Rails.logger).to have_received(:info).with("[SyncTmdbJob] 2 created, 0 updated, 0 excluded, 0 failed")
    end
  end

  describe "second sync" do
    before do
      stub_tmdb("/trending/movie/week", body: tmdb_list(603))
      stub_tmdb("/movie/603", body: matrix)
    end

    it "updates the popularity and the sync time without creating duplicates" do
      travel_to(Time.zone.local(2026, 12, 19, 4)) { run_sync }
      stub_tmdb("/movie/603", body: matrix.merge("popularity" => 123.4))

      result = travel_to(Time.zone.local(2026, 12, 20, 4)) { run_sync }

      expect(result.to_h).to include(created: 0, updated: 1)
      expect(Title.count).to eq(1)
      expect(Title.last).to have_attributes(popularity: 123.4, synced_at: Time.zone.local(2026, 12, 20, 4))
    end
  end

  describe "selection" do
    it "asks TMDB only for titles available in France with an included offer, enough votes and no excluded genre" do
      discover = stub_tmdb("/discover/tv", query: {
        watch_region: "FR", with_watch_monetization_types: "flatrate|free|ads", without_genres: "10763|10764|10766|10767",
        "vote_count.gte": 20, sort_by: "popularity.desc", page: 1
      }, body: tmdb_list)

      run_sync

      expect(discover).to have_been_requested
    end

    it "reads every discover page up to the limit" do
      stub_tmdb("/discover/movie", body: tmdb_list(total_pages: 500))

      run_sync

      expect(a_request(:get, %r{/discover/movie})).to have_been_made.times(SyncTmdbJob::DISCOVER_PAGES)
    end

    it "stops at the last discover page" do
      stub_tmdb("/discover/movie", body: tmdb_list(total_pages: 2))

      run_sync

      expect(a_request(:get, %r{/discover/movie})).to have_been_made.times(2)
    end

    it "fetches a title found both in the trends and in discover only once" do
      stub_tmdb("/trending/movie/week", body: tmdb_list(603))
      stub_tmdb("/discover/movie", body: tmdb_list(603))
      details = stub_tmdb("/movie/603", body: matrix)

      run_sync

      expect(details).to have_been_requested.once
    end
  end

  describe "exclusions" do
    it "skips a talk show from the trends" do
      stub_tmdb("/trending/tv/week", body: tmdb_list(22980))
      stub_tmdb("/tv/22980", body: talk_show)

      result = run_sync

      expect(result.excluded).to eq(1)
      expect(Title.count).to eq(0)
    end

    [ 10763, 10764, 10766, 10767 ].each do |genre_id|
      it "skips a title with the excluded genre #{genre_id}" do
        stub_tmdb("/trending/tv/week", body: tmdb_list(1668))
        stub_tmdb("/tv/1668", body: friends.merge("genres" => [ { "id" => 18, "name" => "Drame" }, { "id" => genre_id, "name" => "Exclu" } ]))

        expect(run_sync.excluded).to eq(1)
      end
    end

    it "skips a title with fewer votes than the minimum" do
      stub_tmdb("/trending/movie/week", body: tmdb_list(603))
      stub_tmdb("/movie/603", body: matrix.merge("vote_count" => 19))

      expect(run_sync.excluded).to eq(1)
    end

    it "keeps a title with exactly the minimum of votes" do
      stub_tmdb("/trending/movie/week", body: tmdb_list(603))
      stub_tmdb("/movie/603", body: matrix.merge("vote_count" => 20))

      expect(run_sync.created).to eq(1)
    end

    it "skips a trending title that is not included in any French subscription, free or ad-supported offer" do
      rent_only = { "results" => { "FR" => { "rent" => [ { "provider_id" => 2, "provider_name" => "Apple TV" } ] } } }
      stub_tmdb("/trending/movie/week", body: tmdb_list(603))
      stub_tmdb("/movie/603", body: matrix.merge("watch/providers" => rent_only))

      expect(run_sync.excluded).to eq(1)
    end
  end

  describe "errors" do
    it "skips a title TMDB no longer knows, logs it and imports the others" do
      allow(Rails.logger).to receive(:warn)
      stub_tmdb("/trending/movie/week", body: tmdb_list(999, 603))
      stub_tmdb("/movie/999", status: 404)
      stub_tmdb("/movie/603", body: matrix)

      result = run_sync

      expect(result.to_h).to include(created: 1, failed: 1)
      expect(Rails.logger).to have_received(:warn).with(/movie 999 skipped: TmdbClient::NotFoundError/)
    end

    it "retries a title after a 429 and imports it" do
      stub_tmdb("/trending/movie/week", body: tmdb_list(603))
      stub_tmdb("/movie/603", status: 429).then.to_return(status: 200, body: matrix.to_json)

      expect(run_sync.created).to eq(1)
    end

    it "skips a title whose response cannot be saved and carries on" do
      allow(Rails.logger).to receive(:warn)
      stub_tmdb("/trending/movie/week", body: tmdb_list(604, 603))
      stub_tmdb("/movie/604", body: matrix.merge("id" => 604, "title" => "", "name" => nil))
      stub_tmdb("/movie/603", body: matrix)

      expect(run_sync.to_h).to include(created: 1, failed: 1)
    end

    it "fails the whole job with a clear message when the token is rejected" do
      stub_tmdb("/trending/movie/week", status: 401)

      expect { run_sync }.to raise_error(TmdbClient::AuthenticationError, /check tmdb.read_access_token/)
    end

    it "fails the whole job when the token is rejected in the middle of the sync" do
      stub_tmdb("/trending/movie/week", body: tmdb_list(603))
      stub_tmdb("/movie/603", status: 401)

      expect { run_sync }.to raise_error(TmdbClient::AuthenticationError)
    end
  end

  it "is scheduled every night in production, after the database backup" do
    schedule = YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true).dig("production", "sync_tmdb")

    expect(schedule).to eq("class" => "SyncTmdbJob", "schedule" => "every day at 4am Europe/Paris")
  end
end
