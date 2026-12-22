require "rails_helper"

RSpec.describe Availability do
  let(:title) { create_title }
  let(:netflix) { create_platform(8, "Netflix") }

  describe "validations" do
    it "accepts TMDB's offer types only" do
      expect(described_class.offer_types.keys).to eq(%w[flatrate free ads rent buy])
      expect(described_class.new(title: title, platform: netflix, region: "FR", offer_type: "link", available_from: Date.current)).not_to be_valid
    end

    it "refuses a departure before the arrival" do
      availability = described_class.new(title: title, platform: netflix, region: "FR", offer_type: "flatrate",
        available_from: Date.new(2026, 12, 2), available_until: Date.new(2026, 12, 1))

      expect(availability).not_to be_valid
    end

    it "accepts a title that arrives and leaves on the same day" do
      expect(make_available(title, netflix, from: Date.new(2026, 12, 1), until_date: Date.new(2026, 12, 1))).to be_persisted
    end
  end

  describe "database constraints" do
    it "allows only one open period per title, platform, region and offer" do
      make_available(title, netflix)

      expect { described_class.insert_all!([ { title_id: title.id, platform_id: netflix.id, region: "FR", offer_type: "flatrate", available_from: Date.current } ]) }
        .to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "allows several closed periods for the same offer" do
      make_available(title, netflix, from: Date.new(2026, 1, 1), until_date: Date.new(2026, 2, 1))
      make_available(title, netflix, from: Date.new(2026, 3, 1), until_date: Date.new(2026, 4, 1))

      expect(make_available(title, netflix, from: Date.new(2026, 5, 1))).to be_persisted
    end

    it "is deleted with its title" do
      make_available(title, netflix)

      expect { title.destroy }.to change(described_class, :count).by(-1)
    end
  end

  describe "#included?" do
    it "is true for a subscription, free or ad-supported offer, false for rent and buy" do
      expect(%w[flatrate free ads rent buy].map { |offer_type| described_class.new(offer_type: offer_type).included? })
        .to eq([ true, true, true, false, false ])
    end
  end
end
