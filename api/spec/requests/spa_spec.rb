require "rails_helper"

RSpec.describe "Front-end pages", type: :request do
  let(:index_html) { "<!doctype html><title>Plaid</title><div id=\"root\"></div>" }
  let(:index_file) { Tempfile.new([ "index", ".html" ]) }

  before do
    index_file.write(index_html)
    index_file.flush
    stub_const("SpaController::INDEX_PATH", Pathname.new(index_file.path))
  end

  after { index_file.close! }

  describe "GET /" do
    it "serves the front-end index.html" do
      get "/"

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("text/html")
      expect(response.body).to eq(index_html)
    end

    it "tells browsers not to cache it, so a deploy is picked up on next load" do
      get "/"

      expect(response.headers["Cache-Control"]).to eq("no-cache")
    end
  end

  describe "GET on a client-side route" do
    it "serves the same index.html so the front-end router can handle it" do
      get "/films/42", headers: { "Accept" => "text/html" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to eq(index_html)
    end
  end

  describe "non-HTML requests" do
    it "does not serve index.html for an unknown JSON URL" do
      get "/unknown.json"

      expect(response).to have_http_status(:not_found)
    end

    it "keeps the health check on /up" do
      get "/up"

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to eq(index_html)
    end
  end

  context "when the front-end has not been built (development)" do
    before { stub_const("SpaController::INDEX_PATH", Pathname.new("/nonexistent/index.html")) }

    it "returns 404" do
      get "/"

      expect(response).to have_http_status(:not_found)
    end
  end
end
