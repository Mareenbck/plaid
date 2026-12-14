require "rails_helper"

RSpec.describe "POST /graphql", type: :request do
  # `@include(if: $show)` makes the response depend on the variables actually reaching the schema.
  let(:conditional_ping) { "query Ping($show: Boolean!) { ping @include(if: $show) }" }

  def execute_graphql(query, **extra_params)
    post "/graphql", params: { query: query, **extra_params }, as: :json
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

  describe "variables" do
    context "when sent as a JSON object" do
      it "passes them to the query" do
        body = execute_graphql(conditional_ping, variables: { show: true })

        expect(response).to have_http_status(:ok)
        expect(body).to eq("data" => { "ping" => "pong" })
      end

      it "lets them change the result" do
        body = execute_graphql(conditional_ping, variables: { show: false })

        expect(body).to eq("data" => {})
      end
    end

    context "when sent as a JSON-encoded string" do
      it "parses and passes them to the query" do
        body = execute_graphql(conditional_ping, variables: '{"show":true}')

        expect(response).to have_http_status(:ok)
        expect(body).to eq("data" => { "ping" => "pong" })
      end
    end

    context "when blank or null" do
      [ "", "null", nil ].each do |blank_variables|
        it "treats #{blank_variables.inspect} as no variables" do
          body = execute_graphql("query Ping { ping }", variables: blank_variables)

          expect(response).to have_http_status(:ok)
          expect(body).to eq("data" => { "ping" => "pong" })
        end
      end
    end

    context "when the string is not valid JSON" do
      it "returns a 400 with a GraphQL error" do
        body = execute_graphql(conditional_ping, variables: "{bad")

        expect(response).to have_http_status(:bad_request)
        expect(body["errors"].first["message"]).to start_with("Invalid variables JSON:")
      end
    end

    context "when the JSON string is not an object" do
      it "returns a 400 naming the received type" do
        body = execute_graphql(conditional_ping, variables: "[1, 2]")

        expect(response).to have_http_status(:bad_request)
        expect(body["errors"].first["message"]).to eq("Invalid variables: expected a JSON object, got Array")
      end
    end

    context "when the value is neither a string nor an object" do
      it "returns a 400 naming the received type" do
        body = execute_graphql(conditional_ping, variables: 42)

        expect(response).to have_http_status(:bad_request)
        expect(body["errors"].first["message"]).to eq("Invalid variables: expected a JSON object, got Integer")
      end
    end
  end
end
