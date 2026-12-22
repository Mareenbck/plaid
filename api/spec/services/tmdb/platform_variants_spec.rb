require "rails_helper"

RSpec.describe Tmdb::PlatformVariants do
  it "ties every variant to a platform listed as a main one" do
    expect(described_class::VARIANTS.values - described_class::MAIN_PLATFORMS.keys).to be_empty
  end

  it "only features main platforms" do
    expect(described_class::FEATURED_PROVIDER_IDS - described_class::MAIN_PLATFORMS.keys).to be_empty
  end

  it "never lists a provider both as a main platform and as a variant" do
    expect(described_class::VARIANTS.keys & described_class::MAIN_PLATFORMS.keys).to be_empty
  end

  {
    1796 => 8, # Netflix Standard with Ads → Netflix
    2100 => 119, # Amazon Prime Video with Ads → Amazon Prime Video
    1825 => 1899, # HBO Max Amazon Channel → HBO Max
    2303 => 531, # Paramount Plus Premium → Paramount Plus
    1853 => 531 # Paramount Plus Apple TV channel → Paramount Plus
  }.each do |variant_id, main_id|
    it "groups the variant #{variant_id} under #{described_class::MAIN_PLATFORMS[main_id]}, as decided in spike 1.0" do
      expect(described_class.main_provider_id(variant_id)).to eq(main_id)
    end
  end

  it "keeps a store apart from the subscription of the same brand" do
    expect(described_class.main_provider_id(2)).to be_nil # Apple TV Store
    expect(described_class.main_provider_id(350)).to be_nil # Apple TV
  end

  it "knows the main platforms and the variants, not the others" do
    expect(described_class.known?(8)).to be(true)
    expect(described_class.known?(1796)).to be(true)
    expect(described_class.known?(9999)).to be(false)
  end
end
