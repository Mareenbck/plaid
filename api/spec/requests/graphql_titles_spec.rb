require "rails_helper"

RSpec.describe "GraphQL titles query", type: :request do
  let(:query) do
    <<~GRAPHQL
      query Titles($kind: TitleKind, $platformSlugs: [String!], $first: Int, $after: String) {
        titles(kind: $kind, platformSlugs: $platformSlugs, first: $first, after: $after) {
          edges {
            cursor
            node {
              id kind title originalTitle releaseYear overview posterUrl genres { name }
              availabilities { platform { id name logoUrl } offerTypes included availableFrom }
              ratings { source score rawValue votesCount }
            }
          }
          pageInfo { hasNextPage endCursor }
        }
      }
    GRAPHQL
  end

  def fetch_titles(**variables)
    post "/graphql", params: { query: query, variables: variables }, as: :json
    expect(response).to have_http_status(:ok)
    response.parsed_body
  end

  def titles_of(body)
    body.dig("data", "titles", "edges").map { |edge| edge.dig("node", "title") }
  end

  describe "fields" do
    it "exposes the title's details, with the poster URL and the release year" do
      title = create_title(kind: "series", title: "Friends", original_title: "Friends", release_date: Date.new(1994, 9, 22),
        overview: "Six amis à New York.", poster_path: "/friends.jpg")

      node = fetch_titles.dig("data", "titles", "edges", 0, "node")

      expect(node.except("genres", "availabilities", "ratings")).to eq(
        "id" => title.id.to_s, "kind" => "SERIES", "title" => "Friends", "originalTitle" => "Friends",
        "releaseYear" => 1994, "overview" => "Six amis à New York.", "posterUrl" => "https://image.tmdb.org/t/p/w342/friends.jpg"
      )
    end

    it "returns null for the poster, year and overview when TMDB has none" do
      create_title(poster_path: nil, release_date: nil, overview: nil)

      node = fetch_titles.dig("data", "titles", "edges", 0, "node")

      expect(node.values_at("posterUrl", "releaseYear", "overview")).to eq([ nil, nil, nil ])
    end
  end

  describe "genres" do
    it "lists the genres of each title in TMDB order" do
      title = create_title(title: "Friends")
      comedy = Genre.create!(tmdb_id: 35, name: "Comédie")
      drama = Genre.create!(tmdb_id: 18, name: "Drame")
      TitleGenre.create!(title: title, genre: drama, position: 1)
      TitleGenre.create!(title: title, genre: comedy, position: 0)

      node = fetch_titles.dig("data", "titles", "edges", 0, "node")

      expect(node["genres"]).to eq([ { "name" => "Comédie" }, { "name" => "Drame" } ])
    end

    it "returns an empty list for a title without genres" do
      create_title

      expect(fetch_titles.dig("data", "titles", "edges", 0, "node", "genres")).to eq([])
    end
  end

  describe "availabilities" do
    let(:netflix) { create_platform(8, "Netflix", logo_path: "/netflix.jpg", display_priority: 0) }
    let(:netflix_ads) { create_platform(1796, "Netflix Standard with Ads", main_platform: netflix) }
    let(:store) { create_platform(2, "Apple TV Store", display_priority: 1) }

    it "shows each main platform once, with its offers, included ones first" do
      title = create_title
      make_available(title, store, offer_type: "buy")
      make_available(title, store, offer_type: "rent")
      make_available(title, netflix_ads, from: Date.new(2026, 12, 3))
      make_available(title, netflix, from: Date.new(2026, 12, 5))

      node = fetch_titles.dig("data", "titles", "edges", 0, "node")

      expect(node["availabilities"]).to eq([
        { "platform" => { "id" => netflix.id.to_s, "name" => "Netflix", "logoUrl" => "https://image.tmdb.org/t/p/w92/netflix.jpg" },
          "offerTypes" => [ "SUBSCRIPTION" ], "included" => true, "availableFrom" => "2026-12-03" },
        { "platform" => { "id" => store.id.to_s, "name" => "Apple TV Store", "logoUrl" => nil },
          "offerTypes" => %w[RENT BUY], "included" => false, "availableFrom" => "2026-12-01" }
      ])
    end

    it "leaves out the platforms the title has left" do
      make_available(create_title, netflix, until_date: Date.new(2026, 12, 20))

      expect(fetch_titles.dig("data", "titles", "edges", 0, "node", "availabilities")).to eq([])
    end

    it "loads the platforms of a whole page in a fixed number of queries" do
      3.times { make_available(create_title, netflix_ads) }
      queries = count_queries { fetch_titles }
      7.times { make_available(create_title, netflix_ads) }

      expect(count_queries { fetch_titles }).to eq(queries)
    end
  end

  describe "ratings" do
    let(:fetched_at) { Time.zone.local(2026, 12, 22, 5, 0) }

    def rate(title, ratings)
      TitleSource.record(title, TitleSource::SOURCES, ratings, fetched_at: fetched_at)
    end

    it "exposes the known ratings, IMDb, Rotten Tomatoes, Metacritic then TMDB" do
      rate(create_title, {
        "tmdb" => { raw_value: "8.268", score: 82.68, votes_count: 29_560 },
        "metacritic" => { raw_value: "73", score: 73.0 },
        "imdb" => { raw_value: "8.7", score: 87.0, votes_count: 2_212_345 },
        "rotten_tomatoes" => { raw_value: "83%", score: 83.0 }
      })

      expect(fetch_titles.dig("data", "titles", "edges", 0, "node", "ratings")).to eq([
        { "source" => "IMDB", "score" => 87.0, "rawValue" => "8.7", "votesCount" => 2_212_345 },
        { "source" => "ROTTEN_TOMATOES", "score" => 83.0, "rawValue" => "83%", "votesCount" => nil },
        { "source" => "METACRITIC", "score" => 73.0, "rawValue" => "73", "votesCount" => nil },
        { "source" => "TMDB", "score" => 82.68, "rawValue" => "8.268", "votesCount" => 29_560 }
      ])
    end

    it "leaves out the sources without a rating" do
      rate(create_title(kind: "series"), { "imdb" => { raw_value: "8.9", score: 89.0 } })

      expect(fetch_titles.dig("data", "titles", "edges", 0, "node", "ratings").pluck("source")).to eq([ "IMDB" ])
    end

    it "is empty for a title not rated yet" do
      create_title

      expect(fetch_titles.dig("data", "titles", "edges", 0, "node", "ratings")).to eq([])
    end

    it "loads the ratings of a whole page in a fixed number of queries" do
      3.times { rate(create_title, { "imdb" => { raw_value: "7.0", score: 70.0 } }) }
      queries = count_queries { fetch_titles }
      7.times { rate(create_title, { "imdb" => { raw_value: "7.0", score: 70.0 } }) }

      expect(count_queries { fetch_titles }).to eq(queries)
    end
  end

  describe "filter by platform" do
    let(:netflix) { create_platform(8, "Netflix") }
    let(:canal) { create_platform(381, "Canal+") }
    let(:hbo) { create_platform(1899, "HBO Max") }

    before do
      make_available(create_title(title: "Friends", popularity: 3, kind: "series"), netflix)
      make_available(create_title(title: "Dune", popularity: 2, kind: "movie"), canal)
      make_available(create_title(title: "Matrix", popularity: 1, kind: "movie"),
        create_platform(1825, "HBO Max Amazon Channel", main_platform: hbo))
      create_title(title: "Nulle part", popularity: 0)
    end

    it "returns only the titles included on Canal+" do
      expect(titles_of(fetch_titles(platformSlugs: [ "canal-plus" ]))).to eq([ "Dune" ])
    end

    it "returns the titles of any of the chosen platforms, most popular first" do
      expect(titles_of(fetch_titles(platformSlugs: %w[canal-plus netflix]))).to eq(%w[Friends Dune])
    end

    it "includes the titles of the variants: a title only on HBO Max Amazon Channel is on HBO Max" do
      expect(titles_of(fetch_titles(platformSlugs: [ "hbo-max" ]))).to eq([ "Matrix" ])
    end

    it "combines with the kind filter" do
      expect(titles_of(fetch_titles(kind: "MOVIE", platformSlugs: %w[netflix hbo-max]))).to eq([ "Matrix" ])
    end

    it "returns every title with an empty list" do
      expect(titles_of(fetch_titles(platformSlugs: [])).size).to eq(4)
    end

    it "returns nothing for an unknown platform" do
      expect(titles_of(fetch_titles(platformSlugs: [ "unknown", "0" ]))).to eq([])
    end

    it "does not filter on a variant's slug: only main platforms are offered" do
      expect(titles_of(fetch_titles(platformSlugs: [ "hbo-max-amazon-channel" ]))).to eq([])
    end
  end

  describe "order" do
    it "returns the most popular titles first" do
      create_title(title: "Moyen", popularity: 50)
      create_title(title: "Top", popularity: 90)
      create_title(title: "Bas", popularity: 10)

      expect(titles_of(fetch_titles)).to eq(%w[Top Moyen Bas])
    end
  end

  describe "filter by kind" do
    before do
      create_title(kind: "movie", title: "Matrix")
      create_title(kind: "series", title: "Friends")
    end

    it "returns only films with MOVIE" do
      expect(titles_of(fetch_titles(kind: "MOVIE"))).to eq([ "Matrix" ])
    end

    it "returns only series with SERIES" do
      expect(titles_of(fetch_titles(kind: "SERIES"))).to eq([ "Friends" ])
    end

    it "returns both without a kind" do
      expect(titles_of(fetch_titles)).to contain_exactly("Matrix", "Friends")
    end

    it "rejects an unknown kind with a GraphQL error" do
      body = fetch_titles(kind: "DOCUMENTARY")

      expect(body["data"]).to be_nil
      expect(body["errors"].first["message"]).to include("kind")
    end
  end

  describe "pagination" do
    before { 25.times { |index| create_title(title: "Titre #{index + 1}", popularity: 100 - index) } }

    it "returns 20 titles by default and says there are more" do
      body = fetch_titles

      expect(titles_of(body).size).to eq(20)
      expect(body.dig("data", "titles", "pageInfo", "hasNextPage")).to be(true)
    end

    it "returns the following titles after the end cursor, without duplicates" do
      first_page = fetch_titles(first: 20)
      second_page = fetch_titles(first: 20, after: first_page.dig("data", "titles", "pageInfo", "endCursor"))

      expect(titles_of(second_page)).to eq((21..25).map { |index| "Titre #{index}" })
      expect(second_page.dig("data", "titles", "pageInfo", "hasNextPage")).to be(false)
      expect(titles_of(first_page) & titles_of(second_page)).to be_empty
    end

    it "never returns more than 50 titles per page" do
      30.times { create_title }

      expect(titles_of(fetch_titles(first: 100)).size).to eq(50)
    end
  end

  context "when the catalogue is empty" do
    it "returns an empty list" do
      body = fetch_titles

      expect(body.dig("data", "titles", "edges")).to eq([])
      expect(body.dig("data", "titles", "pageInfo", "hasNextPage")).to be(false)
    end
  end
end
