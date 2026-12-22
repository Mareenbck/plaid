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

  describe "platforms" do
    let(:netflix) { create_platform(8, "Netflix", display_priority: 0) }
    let(:netflix_ads) { create_platform(1796, "Netflix Standard with Ads", main_platform: netflix) }
    let(:hbo) { create_platform(1899, "HBO Max", display_priority: 5) }
    let(:hbo_channel) { create_platform(1825, "HBO Max Amazon Channel", main_platform: hbo) }
    let(:canal) { create_platform(381, "Canal+", display_priority: 2) }
    let(:store) { create_platform(2, "Apple TV Store", display_priority: 1) }

    describe ".available_on" do
      it "keeps the titles included on one of the platforms" do
        friends = create_title(title: "Friends")
        dune = create_title(title: "Dune")
        create_title(title: "Nulle part")
        make_available(friends, netflix)
        make_available(dune, canal)

        expect(described_class.available_on(%w[netflix canal-plus])).to contain_exactly(friends, dune)
        expect(described_class.available_on([ "canal-plus" ])).to eq([ dune ])
      end

      it "includes the titles of the variants: a title only on HBO Max Amazon Channel is on HBO Max" do
        title = create_title
        make_available(title, hbo_channel)

        expect(described_class.available_on([ "hbo-max" ])).to eq([ title ])
      end

      it "returns each title once, even when it is on several variants" do
        title = create_title
        make_available(title, netflix)
        make_available(title, netflix_ads)

        expect(described_class.available_on([ "netflix" ]).to_a).to eq([ title ])
      end

      it "leaves out a title the platform only rents or sells" do
        make_available(create_title, store, offer_type: "rent")

        expect(described_class.available_on([ "apple-tv-store" ])).to be_empty
      end

      it "leaves out a title that has left the platform" do
        make_available(create_title, netflix, until_date: Date.new(2026, 12, 20))

        expect(described_class.available_on([ "netflix" ])).to be_empty
      end
    end

    describe "#platform_offers" do
      let(:title) { create_title }

      it "shows a platform once, with its variants: one Netflix even with the plan with ads" do
        make_available(title, netflix, from: Date.new(2026, 12, 10))
        make_available(title, netflix_ads, from: Date.new(2026, 12, 5))

        offer = title.platform_offers.sole
        expect(offer).to have_attributes(platform: netflix, offer_types: [ "flatrate" ], available_from: Date.new(2026, 12, 5))
        expect(offer).to be_included
      end

      it "lists the included offers first, then in TMDB's order" do
        make_available(title, store, offer_type: "rent")
        make_available(title, hbo)
        make_available(title, netflix, offer_type: "ads")

        expect(title.platform_offers.map { |offer| offer.platform.name }).to eq([ "Netflix", "HBO Max", "Apple TV Store" ])
      end

      it "lists the offers of a platform in a fixed order, subscription first" do
        make_available(title, store, offer_type: "buy")
        make_available(title, store, offer_type: "rent")

        expect(title.platform_offers.sole).to have_attributes(offer_types: %w[rent buy], included?: false)
      end

      it "ignores the offers that have ended" do
        make_available(title, netflix, until_date: Date.new(2026, 12, 20))

        expect(title.platform_offers).to be_empty
      end
    end
  end
end
