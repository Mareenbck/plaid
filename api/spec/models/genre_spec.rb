require "rails_helper"

RSpec.describe Genre do
  describe "validations" do
    it "accepts the title kinds" do
      expect(described_class.new(tmdb_id: 18, name: "Drame", kinds: %w[movie series])).to be_valid
    end

    it "accepts a genre whose kinds are not known yet" do
      expect(described_class.new(tmdb_id: 18, name: "Drame")).to be_valid
    end

    it "rejects an unknown kind" do
      genre = described_class.new(tmdb_id: 10759, name: "Action & Adventure", kinds: [ "tv" ])

      expect(genre).not_to be_valid
      expect(genre.errors[:kinds]).to include("contains unknown kinds: tv")
    end
  end

  describe ".for_kind" do
    it "returns the genres TMDB offers for a kind, shared ones included" do
      described_class.create!(tmdb_id: 28, name: "Action", kinds: [ "movie" ])
      described_class.create!(tmdb_id: 10768, name: "War & Politics", kinds: [ "series" ])
      described_class.create!(tmdb_id: 18, name: "Drame", kinds: %w[movie series])
      described_class.create!(tmdb_id: 1, name: "Sans type")

      expect(described_class.for_kind("series").pluck(:name)).to contain_exactly("War & Politics", "Drame")
      expect(described_class.for_kind(:movie).pluck(:name)).to contain_exactly("Action", "Drame")
    end
  end
end
