require "rails_helper"

RSpec.describe TitleSource do
  let(:title) { create_title }
  let(:fetched_at) { Time.zone.local(2026, 12, 22, 5, 0) }

  def rating(score, raw_value: score.to_s, **attributes)
    { raw_value: raw_value, score: score }.merge(attributes)
  end

  describe ".score_out_of_ten" do
    it "brings a rating out of 10 to the 0-100 scale, without float noise" do
      expect(described_class.score_out_of_ten("8.8")).to eq(88.0)
      expect(described_class.score_out_of_ten(8.268)).to eq(82.68)
      expect(described_class.score_out_of_ten("10")).to eq(100.0)
    end
  end

  describe ".record" do
    it "stores the given ratings with their fetch time" do
      described_class.record(title, %w[imdb metacritic], { "imdb" => rating(88.0, raw_value: "8.8", votes_count: 120) },
        fetched_at: fetched_at)

      expect(title.title_sources.sole).to have_attributes(
        source: "imdb", raw_value: "8.8", score: 88.0, votes_count: 120, fetched_at: fetched_at
      )
    end

    it "updates a rating already stored" do
      described_class.record(title, %w[imdb], { "imdb" => rating(80.0) }, fetched_at: fetched_at - 7.days)
      described_class.record(title, %w[imdb], { "imdb" => rating(82.0) }, fetched_at: fetched_at)

      expect(title.title_sources.sole).to have_attributes(score: 82.0, fetched_at: fetched_at)
    end

    it "deletes a rating of these sources that is no longer given" do
      described_class.record(title, %w[imdb metacritic], { "imdb" => rating(80.0), "metacritic" => rating(70.0) }, fetched_at: fetched_at)
      described_class.record(title, %w[imdb metacritic], { "imdb" => rating(80.0) }, fetched_at: fetched_at)

      expect(title.title_sources.pluck(:source)).to eq([ "imdb" ])
    end

    it "leaves the other sources alone" do
      described_class.record(title, %w[tmdb], { "tmdb" => rating(82.0) }, fetched_at: fetched_at)
      described_class.record(title, TitleSource::OMDB_SOURCES, {}, fetched_at: fetched_at)

      expect(title.title_sources.pluck(:source)).to eq([ "tmdb" ])
    end

    it "never mixes the ratings of two titles" do
      other = create_title
      described_class.record(other, %w[imdb], { "imdb" => rating(60.0) }, fetched_at: fetched_at)
      described_class.record(title, %w[imdb], {}, fetched_at: fetched_at)

      expect(other.title_sources.sole.score).to eq(60.0)
    end
  end

  describe "constraints" do
    it "keeps the score between 0 and 100" do
      expect(described_class.new(title: title, source: "imdb", raw_value: "11", score: 110, fetched_at: fetched_at)).not_to be_valid
      expect {
        described_class.insert_all!([ { title_id: title.id, source: "imdb", raw_value: "11", score: 110, fetched_at: fetched_at } ])
      }.to raise_error(ActiveRecord::StatementInvalid, /title_sources_score_check/)
    end

    it "allows one rating per title and source" do
      row = { title_id: title.id, source: "imdb", raw_value: "8", score: 80, fetched_at: fetched_at }
      described_class.insert_all!([ row ])

      expect { described_class.insert_all!([ row ]) }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end
end
