# Recorded OMDb responses (spec/fixtures/omdb) and WebMock stubs for the OMDb API.
module OmdbHelpers
  OMDB_URL = "https://www.omdbapi.com/".freeze
  OMDB_TEST_KEY = "test-omdb-key".freeze

  def omdb_fixture(imdb_id)
    JSON.parse(Rails.root.join("spec/fixtures/omdb/#{imdb_id}.json").read)
  end

  # A client that never really sleeps; `sleeps` records the requested delays.
  def omdb_test_client(sleeps = [], **options)
    OmdbClient.new(api_key: OMDB_TEST_KEY, sleeper: ->(seconds) { sleeps << seconds }, **options)
  end

  # Without `imdb_id`, answers for any title.
  def stub_omdb(imdb_id = nil, body: {}, status: 200)
    query = imdb_id ? { "i" => imdb_id } : {}
    stub_request(:get, OMDB_URL).with(query: hash_including(query))
      .to_return(status: status, body: body.to_json, headers: { "Content-Type" => "application/json" })
  end

  def omdb_error(message)
    { "Response" => "False", "Error" => message }
  end

  def omdb_record(imdb_id, type: "movie", year: "2020", **fields)
    { "Response" => "True", "imdbID" => imdb_id, "Title" => "Titre", "Type" => type, "Year" => year,
      "imdbRating" => "7.0", "imdbVotes" => "1,000", "Metascore" => "N/A", "Ratings" => [] }.merge(fields.transform_keys(&:to_s))
  end
end

RSpec.configure { |config| config.include OmdbHelpers }
