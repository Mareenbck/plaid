require "rails_helper"

RSpec.describe ApiUsage do
  let(:today) { Date.new(2026, 12, 22) }

  describe ".reserve" do
    it "counts the requests of the day, one by one" do
      3.times { described_class.reserve("omdb", limit: 900, day: today) }

      expect(described_class.used("omdb", day: today)).to eq(3)
    end

    it "refuses, without counting, once the limit is reached" do
      results = Array.new(4) { described_class.reserve("omdb", limit: 3, day: today) }

      expect(results).to eq([ true, true, true, false ])
      expect(described_class.used("omdb", day: today)).to eq(3)
    end

    it "starts again from zero the next day" do
      3.times { described_class.reserve("omdb", limit: 3, day: today) }

      expect(described_class.reserve("omdb", limit: 3, day: today + 1)).to be(true)
      expect(described_class.used("omdb", day: today + 1)).to eq(1)
    end

    it "counts each provider apart" do
      described_class.reserve("omdb", limit: 1, day: today)

      expect(described_class.reserve("other", limit: 1, day: today)).to be(true)
    end

    it "refuses everything with no budget" do
      expect(described_class.reserve("omdb", limit: 0, day: today)).to be(false)
      expect(described_class.used("omdb", day: today)).to eq(0)
    end

    it "counts the day in Paris time" do
      travel_to Time.utc(2026, 12, 22, 23, 30) do # 00:30 on the 23rd in Paris
        described_class.reserve("omdb", limit: 900)
      end

      expect(described_class.used("omdb", day: Date.new(2026, 12, 23))).to eq(1)
    end
  end

  describe ".used" do
    it "is 0 when nothing was requested that day" do
      expect(described_class.used("omdb", day: today)).to eq(0)
    end
  end
end
