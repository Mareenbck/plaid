require "rails_helper"

RSpec.describe Title do
  describe "validations" do
    it "is valid with a TMDB id, a kind and a title" do
      expect(described_class.new(tmdb_id: 603, kind: "movie", title: "Matrix")).to be_valid
    end

    it "requires a TMDB id" do
      title = described_class.new(kind: "movie", title: "Matrix")

      expect(title).not_to be_valid
      expect(title.errors[:tmdb_id]).to be_present
    end

    it "requires a positive integer TMDB id" do
      expect(described_class.new(tmdb_id: 0, kind: "movie", title: "Matrix")).not_to be_valid
      expect(described_class.new(tmdb_id: 1.5, kind: "movie", title: "Matrix")).not_to be_valid
    end

    it "requires a title" do
      title = described_class.new(tmdb_id: 603, kind: "movie", title: "")

      expect(title).not_to be_valid
      expect(title.errors[:title]).to be_present
    end

    it "requires a kind" do
      title = described_class.new(tmdb_id: 603, title: "Matrix")

      expect(title).not_to be_valid
      expect(title.errors[:kind]).to be_present
    end

    it "rejects an unknown kind instead of raising" do
      title = described_class.new(tmdb_id: 603, kind: "tv", title: "Matrix")

      expect(title).not_to be_valid
      expect(title.errors[:kind]).to be_present
    end

    it "accepts a missing IMDb id" do
      expect(described_class.new(tmdb_id: 603, kind: "movie", title: "Matrix", imdb_id: nil)).to be_valid
    end

    it "rejects a malformed IMDb id" do
      title = described_class.new(tmdb_id: 603, kind: "movie", title: "Matrix", imdb_id: "0133093")

      expect(title).not_to be_valid
      expect(title.errors[:imdb_id]).to be_present
    end
  end

  describe "uniqueness of the TMDB id" do
    before { create_title(tmdb_id: 1399, kind: "movie") }

    it "rejects the same TMDB id twice for the same kind" do
      duplicate = described_class.new(tmdb_id: 1399, kind: "movie", title: "Doublon")

      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:tmdb_id]).to be_present
    end

    it "accepts the same TMDB id for a film and a series, since TMDB numbers them separately" do
      expect(described_class.new(tmdb_id: 1399, kind: "series", title: "Game of Thrones")).to be_valid
    end

    it "is also enforced by the database" do
      expect {
        described_class.insert_all!([ { tmdb_id: 1399, kind: "movie", title: "Doublon" } ])
      }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  it "refuses an unknown kind at the database level too" do
    expect {
      described_class.insert_all!([ { tmdb_id: 1, kind: "tv", title: "Série" } ])
    }.to raise_error(ActiveRecord::StatementInvalid, /titles_kind_check/)
  end

  describe ".by_popularity" do
    it "returns the most popular titles first, then by creation order on a tie" do
      low = create_title(popularity: 10)
      tie_first = create_title(popularity: 50)
      tie_second = create_title(popularity: 50)
      high = create_title(popularity: 90)

      expect(described_class.by_popularity).to eq([ high, tie_first, tie_second, low ])
    end
  end

  describe "#poster_url" do
    it "builds the TMDB image URL from the poster path" do
      title = described_class.new(poster_path: "/abc.jpg")

      expect(title.poster_url).to eq("https://image.tmdb.org/t/p/w342/abc.jpg")
    end

    it "is nil when there is no poster" do
      expect(described_class.new(poster_path: nil).poster_url).to be_nil
      expect(described_class.new(poster_path: "").poster_url).to be_nil
    end
  end

  describe "#release_year" do
    it "is the year of the release date" do
      expect(described_class.new(release_date: Date.new(1999, 3, 31)).release_year).to eq(1999)
    end

    it "is nil without a release date" do
      expect(described_class.new(release_date: nil).release_year).to be_nil
    end
  end
end
