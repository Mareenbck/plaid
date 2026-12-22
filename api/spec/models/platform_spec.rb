require "rails_helper"

RSpec.describe Platform do
  let(:netflix) { create_platform(8, "Netflix", display_priority: 0) }
  let(:netflix_ads) { create_platform(1796, "Netflix Standard with Ads", main_platform: netflix) }

  describe "validations" do
    it "requires a unique TMDB provider id and a name" do
      netflix

      expect(described_class.new(tmdb_provider_id: 8, name: "Netflix")).not_to be_valid
      expect(described_class.new(tmdb_provider_id: 9)).not_to be_valid
    end

    it "refuses a variant of a variant" do
      variant = described_class.new(tmdb_provider_id: 1, name: "Netflix via Amazon", main_platform: netflix_ads)

      expect(variant).not_to be_valid
      expect(variant.errors[:main_platform]).to include("must be a main platform, not a variant")
    end

    it "refuses a platform that is its own main platform" do
      netflix.main_platform = netflix

      expect(netflix).not_to be_valid
    end
  end

  describe ".slug_for" do
    {
      "Netflix" => "netflix", "Canal+" => "canal-plus", "HBO Max" => "hbo-max", "M6+" => "m6-plus",
      "Pathé Home" => "pathe-home", "Paramount+ Amazon Channel" => "paramount-plus-amazon-channel"
    }.each do |name, slug|
      it "turns #{name.inspect} into #{slug.inspect}" do
        expect(described_class.slug_for(name)).to eq(slug)
      end
    end
  end

  describe "slug" do
    it "must be unique and look like a URL segment" do
      netflix

      expect(described_class.new(tmdb_provider_id: 9, name: "Netflix bis", slug: "netflix")).not_to be_valid
      expect(described_class.new(tmdb_provider_id: 9, name: "Netflix bis", slug: "Netflix Bis")).not_to be_valid
    end
  end

  describe "#featured?" do
    it "is true for the 13 well-known platforms, false for the others" do
      expect(netflix).to be_featured
      expect(create_platform(1715, "Shahid VIP")).not_to be_featured
      expect(Tmdb::PlatformVariants::FEATURED_PROVIDER_IDS.size).to eq(13)
    end
  end

  describe "#main" do
    it "is the main platform of a variant, and the platform itself otherwise" do
      expect(netflix_ads.main).to eq(netflix)
      expect(netflix.main).to eq(netflix)
    end
  end

  describe "#logo_url" do
    it "points to the TMDB image CDN, or is nil without a logo" do
      expect(create_platform(337, "Disney Plus", logo_path: "/disney.jpg").logo_url).to eq("https://image.tmdb.org/t/p/w92/disney.jpg")
      expect(create_platform(338, "Sans logo").logo_url).to be_nil
    end
  end

  describe ".with_included_titles" do
    let(:title) { create_title }

    it "lists a main platform with a title included in a subscription, free or with ads" do
      %w[flatrate free ads].each_with_index do |offer_type, index|
        make_available(title, create_platform(100 + index, "Plateforme #{offer_type}"), offer_type: offer_type)
      end

      expect(described_class.with_included_titles.count).to eq(3)
    end

    it "lists the main platform, not the variant, when only the variant has titles" do
      make_available(title, netflix_ads)

      expect(described_class.with_included_titles).to eq([ netflix ])
    end

    it "leaves out a platform with rent or buy offers only" do
      store = create_platform(2, "Apple TV Store")
      make_available(title, store, offer_type: "rent")
      make_available(title, store, offer_type: "buy")

      expect(described_class.with_included_titles).to be_empty
    end

    it "leaves out a platform whose titles have all left" do
      make_available(title, netflix, until_date: Date.new(2026, 12, 20))

      expect(described_class.with_included_titles).to be_empty
    end
  end

  describe ".by_display_priority" do
    it "follows TMDB's order, then the name for the platforms TMDB does not rank" do
      create_platform(1, "Zeta")
      create_platform(2, "Alpha")
      create_platform(3, "Second", display_priority: 5)
      create_platform(4, "First", display_priority: 1)

      expect(described_class.by_display_priority.pluck(:name)).to eq(%w[First Second Alpha Zeta])
    end
  end
end
