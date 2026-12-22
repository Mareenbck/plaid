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
    stub_tmdb("/genre/movie/list", body: tmdb_fixture("genres_movie"))
    stub_tmdb("/genre/tv/list", body: tmdb_fixture("genres_tv"))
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

      expect(Rails.logger).to have_received(:info).with("[SyncTmdbJob] 27 genres, 2 created, 0 updated, 0 excluded, 0 removed, 0 failed")
    end
  end

  describe "genres" do
    it "stores TMDB's genre lists with the kinds each genre is offered for" do
      run_sync

      expect(Genre.find_by(tmdb_id: 28)).to have_attributes(name: "Action", kinds: [ "movie" ])
      expect(Genre.find_by(tmdb_id: 10768)).to have_attributes(name: "War & Politics", kinds: [ "series" ])
      expect(Genre.find_by(tmdb_id: 18)).to have_attributes(name: "Drame", kinds: %w[movie series])
    end

    it "knows the series genres before any series carries them" do
      run_sync

      expect(Title.count).to eq(0)
      expect(Genre.for_kind("series").pluck(:name)).to include("War & Politics", "Action & Adventure")
    end

    it "keeps the kinds of a genre after importing a title that carries it" do
      stub_tmdb("/trending/movie/week", body: tmdb_list(603))
      stub_tmdb("/movie/603", body: matrix)

      run_sync

      expect(Genre.find_by(tmdb_id: 878)&.kinds).to eq([ "movie" ])
      expect(Title.last.genres).to include(Genre.find_by(tmdb_id: 878))
    end

    it "fails the job without importing titles when a genre list cannot be fetched" do
      stub_tmdb("/genre/tv/list", status: 503)
      stub_tmdb("/trending/movie/week", body: tmdb_list(603))

      expect { run_sync }.to raise_error(TmdbClient::Error, %r{/genre/tv/list})
      expect(Title.count).to eq(0)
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

  describe "titles already in the catalogue" do
    let!(:known) { create_title(tmdb_id: 603, kind: "movie", title: "Matrix") }

    it "refreshes a known title even when it is no longer in the trends or discover" do
      details = stub_tmdb("/movie/603", body: matrix.merge("popularity" => 1.5))

      result = run_sync

      expect(details).to have_been_requested.once
      expect(result.updated).to eq(1)
      expect(known.reload.popularity).to eq(1.5)
    end

    it "closes its availabilities when it has left every platform, instead of excluding it" do
      make_available(known, create_platform(1899, "HBO Max"), from: Date.new(2026, 12, 1))
      stub_tmdb("/movie/603", body: matrix.merge("watch/providers" => { "results" => {} }))

      result = travel_to(Time.zone.local(2026, 12, 22, 4)) { run_sync }

      expect(result.to_h).to include(updated: 1, excluded: 0)
      expect(known.availabilities.sole.available_until).to eq(Date.new(2026, 12, 22))
    end

    it "fetches a known title found in the lists only once" do
      stub_tmdb("/trending/movie/week", body: tmdb_list(603))
      details = stub_tmdb("/movie/603", body: matrix)

      run_sync

      expect(details).to have_been_requested.once
    end

    context "when TMDB no longer knows it (deleted or merged)" do
      before do
        make_available(known, create_platform(1899, "HBO Max"), from: Date.new(2026, 12, 1))
        stub_tmdb("/movie/603", status: 404)
      end

      it "closes its availabilities on the sync day and counts it as removed, not failed" do
        result = travel_to(Time.zone.local(2026, 12, 22, 4)) { run_sync }

        expect(result.to_h).to include(removed: 1, failed: 0)
        expect(known.availabilities.sole.available_until).to eq(Date.new(2026, 12, 22))
      end

      it "keeps the title and its history" do
        run_sync

        expect(Title.find_by(tmdb_id: 603)).to be_present
        expect(known.availabilities.count).to eq(1)
      end

      it "logs it" do
        allow(Rails.logger).to receive(:info)

        run_sync

        expect(Rails.logger).to have_received(:info).with("[SyncTmdbJob] movie 603 no longer on TMDB: availabilities closed")
      end
    end

    it "does not stop the job when many known titles in a row are gone from TMDB" do
      (1..6).each { |index| create_title(tmdb_id: 700 + index, kind: "movie") }
      stub_tmdb("/movie/603", body: matrix)
      stub_request(:get, %r{/movie/70[1-6]\?}).to_return(status: 404)

      expect(run_sync.to_h).to include(updated: 1, removed: 6, failed: 0)
    end

    it "only refreshes the known titles of the kind being synced" do
      create_title(tmdb_id: 1668, kind: "series", title: "Friends")
      stub_tmdb("/movie/603", body: matrix)
      series = stub_tmdb("/tv/1668", body: friends)

      run_sync

      expect(series).to have_been_requested.once
      expect(a_request(:get, %r{/movie/1668})).not_to have_been_made
    end
  end

  describe "platforms" do
    it "records the platforms of each imported title, dated on the sync day" do
      stub_tmdb("/discover/tv", body: tmdb_list(1668))
      stub_tmdb("/tv/1668", body: friends)

      travel_to(Time.zone.local(2026, 12, 22, 4)) { run_sync }

      expect(Availability.distinct.pluck(:available_from)).to eq([ Date.new(2026, 12, 22) ])
      expect(Title.sole.platform_offers.map { |offer| offer.platform.name }).to eq([ "Netflix", "Molotov TV", "TF1+" ])
    end

    it "dates a sync in the night with the French day" do
      stub_tmdb("/discover/tv", body: tmdb_list(1668))
      stub_tmdb("/tv/1668", body: friends)

      travel_to(Time.utc(2026, 12, 21, 23, 30)) { run_sync } # 0:30 on Dec 22 in Paris

      expect(Availability.distinct.pluck(:available_from)).to eq([ Date.new(2026, 12, 22) ])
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

    context "when TMDB goes down in the middle of the sync" do
      before do
        allow(Rails.logger).to receive(:warn)
        stub_tmdb("/trending/movie/week", body: tmdb_list(603, 1, 2, 3, 4, 5, 6, 7))
        stub_tmdb("/movie/603", body: matrix)
        stub_request(:get, %r{/movie/[1-7]\?}).to_return(status: 503)
      end

      it "fails the job after 5 titles failed in a row, keeping what was already imported" do
        expect { run_sync }.to raise_error(SyncTmdbJob::TooManyFailures, /5 titles failed in a row.*1 created.*5 failed/)
        expect(Title.pluck(:tmdb_id)).to eq([ 603 ])
      end

      it "stops calling TMDB instead of retrying every remaining title" do
        expect { run_sync }.to raise_error(SyncTmdbJob::TooManyFailures)

        expect(a_request(:get, %r{/movie/[67]\?})).not_to have_been_made
        expect(a_request(:get, %r{/discover/tv})).not_to have_been_made
      end
    end

    it "tolerates isolated failures as long as they are not 5 in a row" do
      allow(Rails.logger).to receive(:warn)
      stub_tmdb("/trending/movie/week", body: tmdb_list(1, 2, 3, 4, 603, 5, 6, 7, 8))
      stub_request(:get, %r{/movie/[1-8]\?}).to_return(status: 404)
      stub_tmdb("/movie/603", body: matrix)

      expect(run_sync.to_h).to include(created: 1, failed: 8)
    end

    it "fails the job at once on an error that is not about one title, such as the database going away" do
      stub_tmdb("/trending/movie/week", body: tmdb_list(603, 604))
      stub_tmdb("/movie/603", body: matrix)
      importer = instance_double(Tmdb::TitleImporter)
      allow(Tmdb::TitleImporter).to receive(:new).and_return(importer)
      allow(importer).to receive(:call).and_raise(ActiveRecord::ConnectionNotEstablished, "connection lost")

      expect { run_sync }.to raise_error(ActiveRecord::ConnectionNotEstablished)
      expect(a_request(:get, %r{/movie/604})).not_to have_been_made
    end
  end

  describe "only one sync at a time" do
    # Another process holding the lock, e.g. the nightly job while `tmdb:sync` is run by hand.
    # A raw connection: in tests, the pool hands every caller the same one.
    def with_lock_held_elsewhere
      config = ActiveRecord::Base.connection_db_config.configuration_hash
      other = PG.connect(host: config[:host], port: config[:port], user: config[:username], password: config[:password],
                         dbname: config[:database], gssencmode: "disable")
      other.exec("SELECT pg_advisory_lock(#{SyncTmdbJob::LOCK_ID})")
      yield
    ensure
      other&.close
    end

    it "stops at once, without calling TMDB, when another sync is running" do
      with_lock_held_elsewhere do
        expect { run_sync }.to raise_error(SyncTmdbJob::AlreadyRunning, /already running/)
      end

      expect(a_request(:get, /themoviedb/)).not_to have_been_made
    end

    it "releases the lock at the end, so the next sync can run" do
      run_sync

      expect { run_sync }.not_to raise_error
    end

    it "releases the lock when the sync fails" do
      stub_tmdb("/trending/movie/week", status: 401)
      expect { run_sync }.to raise_error(TmdbClient::AuthenticationError)
      stub_tmdb("/trending/movie/week", body: tmdb_list)

      expect { run_sync }.not_to raise_error
    end
  end

  it "is scheduled every night in production, after the database backup" do
    schedule = YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true).dig("production", "sync_tmdb")

    expect(schedule).to include("class" => "SyncTmdbJob", "schedule" => "every day at 4am Europe/Paris")
  end
end
