require "rails_helper"

RSpec.describe TmdbClient do
  let(:sleeps) { [] }
  let(:client) { tmdb_test_client(sleeps) }
  let(:movie) { tmdb_fixture("movie_603") }

  describe "#details" do
    it "authenticates with the bearer token and asks for French details with ids, keywords and providers" do
      request = stub_request(:get, "https://api.themoviedb.org/3/movie/603")
        .with(
          headers: { "Authorization" => "Bearer test-token" },
          query: { language: "fr-FR", append_to_response: "external_ids,keywords,watch/providers" }
        )
        .to_return(status: 200, body: movie.to_json)

      expect(client.details("movie", 603)).to eq(movie)
      expect(request).to have_been_requested.once
    end
  end

  describe "#trending and #discover" do
    it "requests the weekly trends of a kind, page by page" do
      stub_tmdb("/trending/tv/week", query: { page: 2 }, body: tmdb_list(1668))

      expect(client.trending("tv", page: 2)["results"]).to eq([ { "id" => 1668 } ])
    end

    it "passes the discover filters through" do
      request = stub_tmdb("/discover/movie", query: { watch_region: "FR", page: 3 }, body: tmdb_list(603))

      client.discover("movie", watch_region: "FR", page: 3)

      expect(request).to have_been_requested
    end
  end

  describe "#genres" do
    it "returns the official French genre list of a kind" do
      stub_tmdb("/genre/tv/list", query: { language: "fr-FR" }, body: tmdb_fixture("genres_tv"))

      expect(client.genres("tv")).to include({ "id" => 10768, "name" => "War & Politics" })
    end
  end

  describe "errors" do
    it "raises an authentication error on 401, without retrying" do
      request = stub_tmdb("/movie/603", status: 401)

      expect { client.details("movie", 603) }.to raise_error(TmdbClient::AuthenticationError, /401/)
      expect(request).to have_been_requested.once
    end

    it "raises a not-found error on 404, without retrying" do
      request = stub_tmdb("/movie/999", status: 404)

      expect { client.details("movie", 999) }.to raise_error(TmdbClient::NotFoundError, /404/)
      expect(request).to have_been_requested.once
    end

    it "does not retry other client errors" do
      request = stub_tmdb("/movie/603", status: 422)

      expect { client.details("movie", 603) }.to raise_error(TmdbClient::Error, /422/)
      expect(request).to have_been_requested.once
    end

    it "refuses to start without a token" do
      expect { described_class.new(token: nil) }.to raise_error(TmdbClient::AuthenticationError, /tmdb.read_access_token/)
    end
  end

  describe "retries" do
    it "retries after a 429, waiting as long as TMDB asks" do
      stub_tmdb("/movie/603", status: 429, headers: { "Retry-After" => "3" })
        .then.to_return(status: 200, body: movie.to_json)

      expect(client.details("movie", 603)).to eq(movie)
      expect(sleeps).to include(3)
    end

    it "retries server errors with a growing delay, then gives up after 4 attempts" do
      request = stub_tmdb("/movie/603", status: 503)

      expect { client.details("movie", 603) }.to raise_error(TmdbClient::Error, /after 4 attempts/)
      expect(request).to have_been_requested.times(4)
      expect(sleeps.select { |seconds| seconds >= 1 }).to eq([ 1, 2, 4 ])
    end

    it "retries a network timeout" do
      stub_request(:get, %r{/movie/603}).to_timeout.then.to_return(status: 200, body: movie.to_json)

      expect(client.details("movie", 603)).to eq(movie)
    end
  end

  describe "rate" do
    it "waits between two requests to stay around 20 requests per second" do
      stub_tmdb("/movie/603", body: movie)

      2.times { client.details("movie", 603) }

      expect(sleeps).to contain_exactly(a_value_between(0, TmdbClient::MIN_INTERVAL))
    end
  end
end
