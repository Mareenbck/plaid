require "rails_helper"

RSpec.describe EnrichOmdbJob do
  let(:now) { Time.zone.local(2026, 12, 22, 5, 0) }
  let(:log) { StringIO.new }

  around { |example| travel_to(now) { example.run } }

  before do
    allow(OmdbClient).to receive(:new).and_return(omdb_test_client)
    allow(Rails).to receive(:logger).and_return(Logger.new(log))
  end

  def run_job
    described_class.perform_now
  end

  def movie(imdb_id, **attributes)
    create_title(kind: "movie", imdb_id: imdb_id, release_date: Date.new(2020, 1, 1), **attributes)
  end

  # Titles in the order OMDb was asked about them.
  def asked_imdb_ids
    WebMock::RequestRegistry.instance.requested_signatures.hash.keys.map { |signature| signature.uri.query_values["i"] }
  end

  describe "ratings" do
    it "records the OMDb ratings of the catalogue's titles" do
      matrix = create_title(kind: "movie", imdb_id: "tt0133093", release_date: Date.new(1999, 3, 31))
      friends = create_title(kind: "series", imdb_id: "tt0108778", release_date: Date.new(1994, 9, 22))
      stub_omdb("tt0133093", body: omdb_fixture("tt0133093"))
      stub_omdb("tt0108778", body: omdb_fixture("tt0108778"))

      result = run_job

      expect(result.to_h).to include(imported: 2, mismatched: 0, not_found: 0, failed: 0, quota_reached: false)
      expect(matrix.title_sources.pluck(:source)).to contain_exactly("imdb", "rotten_tomatoes", "metacritic")
      expect(friends.title_sources.pluck(:source)).to eq([ "imdb" ])
      expect([ matrix, friends ].map { |title| title.reload.omdb_checked_at }).to all(eq(now))
    end

    it "logs a summary with today's OMDb requests" do
      movie("tt0000001")
      stub_omdb(body: omdb_record("tt0000001"))

      run_job

      expect(log.string).to include("[EnrichOmdbJob] 1 imported, 0 mismatched, 0 not found, 0 failed (1 OMDb requests today)")
    end

    it "counts a title whose OMDb record is someone else's as mismatched" do
      movie("tt0000001")
      stub_omdb(body: omdb_record("tt0000001", year: "2015"))

      expect(run_job.mismatched).to eq(1)
    end

    it "counts a title unknown to OMDb as not found, and does not ask again before a week" do
      title = movie("tt0000001")
      stub_omdb(body: omdb_error("Incorrect IMDb ID."))

      expect(run_job.not_found).to eq(1)
      expect(title.reload.omdb_checked_at).to eq(now)
    end
  end

  describe "which titles" do
    it "leaves out the titles without IMDb id" do
      create_title(imdb_id: nil)
      request = stub_omdb(body: omdb_record("tt0000001"))

      run_job

      expect(request).not_to have_been_requested
    end

    it "does not ask again about a title checked 3 days ago" do
      movie("tt0000001", omdb_checked_at: now - 3.days)
      request = stub_omdb(body: omdb_record("tt0000001"))

      run_job

      expect(request).not_to have_been_requested
    end

    it "asks again from the 7th day, at any hour" do
      movie("tt0000001", omdb_checked_at: (now - 7.days).change(hour: 23))
      movie("tt0000002", omdb_checked_at: (now - 6.days).change(hour: 0, min: 1))
      stub_omdb(body: omdb_record("tt0000001"))

      run_job

      expect(asked_imdb_ids).to eq([ "tt0000001" ])
    end

    it "asks first about the titles never checked, then about the oldest checks, the most popular first" do
      movie("tt0000001", popularity: 90, omdb_checked_at: now - 10.days)
      movie("tt0000002", popularity: 10)
      movie("tt0000003", popularity: 50, omdb_checked_at: now - 8.days)
      movie("tt0000004", popularity: 30)
      stub_omdb(body: omdb_record("tt0000001"))

      run_job

      expect(asked_imdb_ids).to eq(%w[tt0000004 tt0000002 tt0000001 tt0000003])
    end
  end

  describe "quota" do
    it "enriches 900 of 1,200 titles, the most popular first, and the others the next day" do
      now = Time.current
      Title.insert_all!(Array.new(1200) do |index|
        { tmdb_id: index + 1, kind: "movie", title: "Titre #{index}", imdb_id: format("tt%07d", index + 1),
          popularity: 1200 - index, created_at: now, updated_at: now }
      end)
      stub_omdb(body: omdb_record("tt0000001"))

      result = run_job

      expect(result.to_h).to include(imported: 900, quota_reached: true)
      expect(ApiUsage.used("omdb")).to eq(900)
      expect(Title.where.not(omdb_checked_at: nil).maximum(:imdb_id)).to eq("tt0000900")

      travel 1.day
      expect(run_job.imported).to eq(300)
    end

    it "spends only what is left when run again the same day" do
      ApiUsage.create!(provider: "omdb", day: Date.current, requests_count: 899)
      3.times { |index| movie("tt000000#{index + 1}") }
      request = stub_omdb(body: omdb_record("tt0000001"))

      expect(run_job.to_h).to include(imported: 1, quota_reached: true)
      expect(run_job.to_h).to include(imported: 0, quota_reached: true)
      expect(request).to have_been_requested.once
      expect(ApiUsage.used("omdb")).to eq(900)
    end

    it "stops when OMDb says its limit is reached, with the request counted" do
      movie("tt0000001", popularity: 2)
      untouched = movie("tt0000002", popularity: 1)
      request = stub_omdb(body: omdb_error("Request limit reached!"), status: 401)

      result = run_job

      expect(result.to_h).to include(imported: 0, failed: 0, quota_reached: true)
      expect(request).to have_been_requested.once
      expect(ApiUsage.used("omdb")).to eq(1)
      expect(untouched.reload.omdb_checked_at).to be_nil
      expect(log.string).to include("Request limit reached!")
    end
  end

  describe "failures" do
    it "skips a title OMDb answers with an error about, and asks again in a week, not every night" do
      title = movie("tt0000001")
      stub_omdb(body: omdb_error("Error getting data."))

      expect(run_job.failed).to eq(1)
      expect(title.reload.omdb_checked_at).to eq(now)
      expect(log.string).to include("movie tt0000001 skipped (asked again in a week)", "Error getting data.")
    end

    it "skips a title on a server or network failure, and tries it again the next night" do
      title = movie("tt0000001")
      stub_omdb(status: 503)

      expect(run_job.failed).to eq(1)
      expect(title.reload.omdb_checked_at).to be_nil
      expect(log.string).to include("movie tt0000001 skipped (asked again tomorrow)", "after 3 attempts")
    end

    it "gets past titles OMDb keeps failing on, from one night to the next" do
      6.times { |index| movie("tt000000#{index + 1}", popularity: 10 - index) }
      movie("tt0000007", popularity: 1)
      stub_omdb(body: omdb_error("Error getting data."))
      stub_omdb("tt0000007", body: omdb_record("tt0000007"))

      expect { run_job }.to raise_error(EnrichOmdbJob::TooManyFailures)
      travel 1.day
      expect(run_job.to_h).to include(imported: 1, failed: 1)
    end

    it "stops after 5 failures in a row" do
      6.times { |index| movie("tt000000#{index + 1}") }
      request = stub_omdb(body: omdb_error("Error getting data."))

      expect { run_job }.to raise_error(EnrichOmdbJob::TooManyFailures, /5 titles failed in a row/)
      expect(request).to have_been_requested.times(5)
    end

    it "stops at once when the key is rejected" do
      2.times { |index| movie("tt000000#{index + 1}") }
      request = stub_omdb(body: omdb_error("Invalid API key!"), status: 401)

      expect { run_job }.to raise_error(OmdbClient::AuthenticationError)
      expect(request).to have_been_requested.once
    end

    it "never writes the API key in the logs" do
      movie("tt0000001")
      stub_request(:get, OmdbHelpers::OMDB_URL).with(query: hash_including({}))
        .to_raise(SocketError.new("Failed to open https://www.omdbapi.com/?i=tt0000001&apikey=test-omdb-key"))

      run_job

      expect(log.string).to include("skipped")
      expect(log.string).not_to include("test-omdb-key")
    end
  end

  it "is scheduled every night in production, after the TMDB sync" do
    schedule = YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true).dig("production", "enrich_omdb")

    expect(schedule).to include("class" => "EnrichOmdbJob", "schedule" => "every day at 5am Europe/Paris")
  end
end
