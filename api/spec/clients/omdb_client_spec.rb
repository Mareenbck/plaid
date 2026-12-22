require "rails_helper"

RSpec.describe OmdbClient do
  let(:sleeps) { [] }
  let(:client) { omdb_test_client(sleeps) }
  let(:matrix) { omdb_fixture("tt0133093") }

  def used_today
    ApiUsage.used("omdb")
  end

  describe "#title" do
    it "asks OMDb for an IMDb id with the key and returns the record" do
      request = stub_request(:get, "https://www.omdbapi.com/")
        .with(query: { i: "tt0133093", apikey: "test-omdb-key" })
        .to_return(status: 200, body: matrix.to_json)

      expect(client.title("tt0133093")).to eq(matrix)
      expect(request).to have_been_requested.once
    end

    it "counts the request in today's quota" do
      stub_omdb("tt0133093", body: matrix)

      2.times { client.title("tt0133093") }

      expect(used_today).to eq(2)
    end

    it "refuses an id that is not an IMDb id, without calling OMDb" do
      expect { client.title("603&apikey=other") }.to raise_error(ArgumentError)
      expect(used_today).to eq(0)
    end
  end

  describe "quota" do
    it "sends nothing once the daily budget is spent" do
      request = stub_omdb(body: matrix)
      client = omdb_test_client(daily_budget: 2)

      2.times { client.title("tt0133093") }

      expect { client.title("tt0133093") }.to raise_error(OmdbClient::QuotaReached, /budget of 2/)
      expect(request).to have_been_requested.twice
      expect(used_today).to eq(2)
    end

    it "shares the budget with every other client of the day" do
      stub_omdb(body: matrix)
      omdb_test_client(daily_budget: 1).title("tt0133093")

      expect { omdb_test_client(daily_budget: 1).title("tt0133093") }.to raise_error(OmdbClient::QuotaReached)
    end

    it "keeps a budget of 900 requests a day by default, under OMDb's 1,000" do
      ApiUsage.create!(provider: "omdb", day: Date.current, requests_count: 899)
      stub_omdb(body: matrix)

      client.title("tt0133093")

      expect { client.title("tt0133093") }.to raise_error(OmdbClient::QuotaReached)
      expect(client.remaining_today).to eq(0)
    end

    it "stops when OMDb says its own limit is reached, the request being counted" do
      stub_omdb(body: omdb_error("Request limit reached!"), status: 401)

      expect { client.title("tt0133093") }.to raise_error(OmdbClient::QuotaReached, /Request limit reached!/)
      expect(used_today).to eq(1)
    end
  end

  describe "#remaining_today" do
    it "is what is left of the budget" do
      ApiUsage.create!(provider: "omdb", day: Date.current, requests_count: 850)

      expect(client.remaining_today).to eq(50)
    end
  end

  describe "errors" do
    it "raises an authentication error when the key is rejected" do
      stub_omdb(body: omdb_error("Invalid API key!"), status: 401)

      expect { client.title("tt0133093") }.to raise_error(OmdbClient::AuthenticationError, /Invalid API key!/)
    end

    it "raises a not-found error when OMDb does not know the IMDb id" do
      stub_omdb(body: omdb_error("Incorrect IMDb ID."))

      expect { client.title("tt9999999") }.to raise_error(OmdbClient::NotFoundError, /tt9999999/)
    end

    it "tells a failure apart from an absence" do
      request = stub_omdb(body: omdb_error("Error getting data."))

      expect { client.title("tt47723123") }.to raise_error(OmdbClient::TitleError, /Error getting data/)
      expect(request).to have_been_requested.once
    end

    it "raises a plain error on a body that is not JSON" do
      stub_request(:get, OmdbHelpers::OMDB_URL).with(query: hash_including({})).to_return(status: 200, body: "<html>")

      expect { client.title("tt0133093") }.to raise_error(OmdbClient::Error, /without JSON/)
    end

    it "refuses to start without a key" do
      expect { described_class.new(api_key: nil) }.to raise_error(OmdbClient::AuthenticationError, /omdb.api_key/)
    end
  end

  describe "retries" do
    it "retries a server error, each try counting in the quota" do
      stub_omdb(status: 503).then.to_return(status: 200, body: matrix.to_json)

      expect(client.title("tt0133093")).to eq(matrix)
      expect(sleeps).to eq([ 1 ])
      expect(used_today).to eq(2)
    end

    it "gives up after 3 tries" do
      request = stub_omdb(status: 500)

      expect { client.title("tt0133093") }.to raise_error(OmdbClient::Error, /after 3 attempts/)
      expect(request).to have_been_requested.times(3)
    end

    it "stops retrying when the budget runs out" do
      request = stub_omdb(status: 503)

      expect { omdb_test_client(daily_budget: 2).title("tt0133093") }.to raise_error(OmdbClient::QuotaReached)
      expect(request).to have_been_requested.twice
    end
  end

  describe "API key" do
    it "is filtered out of network error messages" do
      stub_request(:get, OmdbHelpers::OMDB_URL).with(query: hash_including({}))
        .to_raise(SocketError.new("Failed to open https://www.omdbapi.com/?i=tt0133093&apikey=test-omdb-key"))

      expect { client.title("tt0133093") }.to raise_error(OmdbClient::Error) { |error|
        expect(error.message).to include("apikey=[FILTERED]")
        expect(error.message).not_to include("test-omdb-key")
      }
    end

    it "does not show in the client's inspection" do
      expect(client.inspect).not_to include("test-omdb-key")
    end
  end
end
