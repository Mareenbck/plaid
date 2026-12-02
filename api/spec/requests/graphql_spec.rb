require "rails_helper"

RSpec.describe "POST /graphql", type: :request do
  def execute_graphql(query)
    post "/graphql", params: { query: query }, as: :json
    response.parsed_body
  end

  describe "ping query" do
    it "returns pong" do
      body = execute_graphql("query Ping { ping }")

      expect(response).to have_http_status(:ok)
      expect(body).to eq("data" => { "ping" => "pong" })
    end
  end

  describe "invalid query" do
    it "returns an error naming the unknown field" do
      body = execute_graphql("query { unknownField }")

      expect(body["data"]).to be_nil
      expect(body["errors"].first["message"]).to eq("Field 'unknownField' doesn't exist on type 'Query'")
    end
  end
end
