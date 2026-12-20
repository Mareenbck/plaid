require "rails_helper"

RSpec.describe "GraphQL titles query", type: :request do
  let(:query) do
    <<~GRAPHQL
      query Titles($kind: TitleKind, $first: Int, $after: String) {
        titles(kind: $kind, first: $first, after: $after) {
          edges { cursor node { id kind title originalTitle releaseYear overview posterUrl genres { name } } }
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

      expect(node.except("genres")).to eq(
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
