# Recorded TMDB responses (spec/fixtures/tmdb) and WebMock stubs for the TMDB API.
module TmdbHelpers
  TMDB_URL = "https://api.themoviedb.org/3".freeze

  def tmdb_fixture(name)
    JSON.parse(Rails.root.join("spec/fixtures/tmdb/#{name}.json").read)
  end

  # A client that never really sleeps; `sleeps` records the requested delays.
  def tmdb_test_client(sleeps = [])
    TmdbClient.new(token: "test-token", sleeper: ->(seconds) { sleeps << seconds })
  end

  def stub_tmdb(path, body: {}, status: 200, query: {}, headers: {})
    stub_request(:get, "#{TMDB_URL}#{path}")
      .with(query: hash_including(query.transform_keys(&:to_s).transform_values(&:to_s)))
      .to_return(status: status, body: body.to_json, headers: { "Content-Type" => "application/json" }.merge(headers))
  end

  def tmdb_list(*ids, total_pages: 1)
    { "page" => 1, "results" => ids.map { |id| { "id" => id } }, "total_pages" => total_pages }
  end
end

RSpec.configure { |config| config.include TmdbHelpers }
