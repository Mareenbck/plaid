require "rails_helper"

RSpec.describe "GraphQL platforms query", type: :request do
  let(:query) { "{ platforms { id name slug featured logoUrl } }" }
  let(:title) { create_title }

  def platform_names
    post "/graphql", params: { query: query }, as: :json
    expect(response).to have_http_status(:ok)
    response.parsed_body.dig("data", "platforms").map { |platform| platform["name"] }
  end

  it "lists the main platforms with titles included now, in TMDB's order" do
    make_available(title, create_platform(381, "Canal+", display_priority: 9))
    make_available(title, create_platform(8, "Netflix", display_priority: 0))

    expect(platform_names).to eq([ "Netflix", "Canal+" ])
  end

  it "lists a main platform once, never its variants" do
    hbo = create_platform(1899, "HBO Max")
    make_available(title, create_platform(1825, "HBO Max Amazon Channel", main_platform: hbo))
    make_available(create_title, hbo)

    expect(platform_names).to eq([ "HBO Max" ])
  end

  it "leaves out the stores that only rent or sell" do
    make_available(title, create_platform(2, "Apple TV Store"), offer_type: "rent")

    expect(platform_names).to eq([])
  end

  it "returns the platform's id, name, slug and logo, and whether it is a well-known one" do
    netflix = create_platform(8, "Netflix", logo_path: "/netflix.jpg")
    shahid = create_platform(1715, "Shahid VIP")
    make_available(title, netflix)
    make_available(title, shahid)

    post "/graphql", params: { query: query }, as: :json

    expect(response.parsed_body.dig("data", "platforms")).to contain_exactly(
      { "id" => netflix.id.to_s, "name" => "Netflix", "slug" => "netflix", "featured" => true,
        "logoUrl" => "https://image.tmdb.org/t/p/w92/netflix.jpg" },
      { "id" => shahid.id.to_s, "name" => "Shahid VIP", "slug" => "shahid-vip", "featured" => false, "logoUrl" => nil }
    )
  end

  it "agrees with the catalogue filter and the cards on what a variant counts for" do
    hbo = create_platform(1899, "HBO Max")
    make_available(title, create_platform(1825, "HBO Max Amazon Channel", main_platform: hbo))
    query = <<~GRAPHQL
      {
        platforms { slug }
        titles(platformSlugs: ["hbo-max"]) { edges { node { id availabilities { platform { slug } } } } }
      }
    GRAPHQL

    post "/graphql", params: { query: query }, as: :json

    data = response.parsed_body["data"]
    expect(data["platforms"]).to eq([ { "slug" => "hbo-max" } ])
    expect(data.dig("titles", "edges").map { |edge| edge.dig("node", "id") }).to eq([ title.id.to_s ])
    expect(data.dig("titles", "edges", 0, "node", "availabilities")).to eq([ { "platform" => { "slug" => "hbo-max" } } ])
  end
end
