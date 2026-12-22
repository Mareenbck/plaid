require "rails_helper"

RSpec.describe Omdb::RatingsImporter do
  let(:log) { StringIO.new }
  let(:importer) { described_class.new(logger: Logger.new(log)) }
  let(:checked_at) { Time.zone.local(2026, 12, 22, 5, 0) }
  let(:matrix) { create_title(kind: "movie", imdb_id: "tt0133093", release_date: Date.new(1999, 3, 31)) }
  let(:friends) { create_title(kind: "series", imdb_id: "tt0108778", release_date: Date.new(1994, 9, 22)) }

  def ratings_of(title)
    title.title_sources.order(:source).to_h { |rating| [ rating.source, [ rating.raw_value, rating.score, rating.votes_count ] ] }
  end

  describe "a film" do
    it "records IMDb, Rotten Tomatoes and Metacritic on a 0-100 scale" do
      expect(importer.call(matrix, omdb_fixture("tt0133093"), checked_at: checked_at)).to eq(:imported)

      expect(ratings_of(matrix)).to eq(
        "imdb" => [ "8.7", 87.0, 2_212_345 ],
        "metacritic" => [ "73", 73.0, nil ],
        "rotten_tomatoes" => [ "83%", 83.0, nil ]
      )
    end

    it "keeps the whole OMDb record once, on the title" do
      record = omdb_fixture("tt0133093")

      importer.call(matrix, record, checked_at: checked_at)

      expect(matrix.reload.omdb_payload).to eq(record)
    end

    it "keeps with each rating its own part of the record and the fetch time" do
      importer.call(matrix, omdb_fixture("tt0133093"), checked_at: checked_at)

      expect(matrix.title_sources.order(:source).to_h { |rating| [ rating.source, rating.payload ] }).to eq(
        "imdb" => { "imdbRating" => "8.7", "imdbVotes" => "2,212,345" },
        "metacritic" => { "Metascore" => "73" },
        "rotten_tomatoes" => { "Source" => "Rotten Tomatoes", "Value" => "83%" }
      )
      expect(matrix.title_sources.map(&:fetched_at)).to all(eq(checked_at))
    end

    it "marks the title as checked" do
      importer.call(matrix, omdb_fixture("tt0133093"), checked_at: checked_at)

      expect(matrix.reload.omdb_checked_at).to eq(checked_at)
    end
  end

  describe "a series" do
    it "records only IMDb: OMDb has no Rotten Tomatoes nor Metacritic for series" do
      importer.call(friends, omdb_fixture("tt0108778"), checked_at: checked_at)

      expect(ratings_of(friends)).to eq("imdb" => [ "8.9", 89.0, 1_123_456 ])
    end
  end

  describe "missing ratings" do
    it "creates no rating for N/A" do
      record = omdb_record("tt0133093", year: "1999", imdbRating: "N/A", imdbVotes: "N/A", Metascore: "N/A")

      importer.call(matrix, record, checked_at: checked_at)

      expect(matrix.title_sources).to be_empty
      expect(matrix.reload).to have_attributes(omdb_checked_at: checked_at, omdb_payload: record)
    end

    it "keeps an IMDb rating without vote count" do
      importer.call(matrix, omdb_record("tt0133093", year: "1999", imdbRating: "6.5", imdbVotes: "N/A"), checked_at: checked_at)

      expect(ratings_of(matrix)).to eq("imdb" => [ "6.5", 65.0, nil ])
    end

    it "drops a rating that became N/A since the last check" do
      importer.call(matrix, omdb_fixture("tt0133093"), checked_at: checked_at - 7.days)

      importer.call(matrix, omdb_fixture("tt0133093").merge("Metascore" => "N/A"), checked_at: checked_at)

      expect(ratings_of(matrix).keys).to eq(%w[imdb rotten_tomatoes])
    end

    it "ignores malformed values" do
      record = omdb_record("tt0133093", year: "1999", imdbRating: "11.0", Metascore: "abc",
        Ratings: [ { "Source" => "Rotten Tomatoes", "Value" => "Fresh" } ])

      importer.call(matrix, record, checked_at: checked_at)

      expect(matrix.title_sources).to be_empty
    end

    it "leaves the TMDB rating alone" do
      TitleSource.record(matrix, %w[tmdb], { "tmdb" => { raw_value: "8.2", score: 82.0 } }, fetched_at: checked_at)

      importer.call(matrix, omdb_record("tt0133093", year: "1999", imdbRating: "N/A"), checked_at: checked_at)

      expect(ratings_of(matrix).keys).to eq([ "tmdb" ])
    end
  end

  describe "match check" do
    it "records nothing when OMDb's year is more than a year away, and logs it" do
      result = importer.call(matrix, omdb_fixture("tt0133093").merge("Year" => "2003"), checked_at: checked_at)

      expect(result).to eq(:mismatched)
      expect(matrix.title_sources).to be_empty
      expect(matrix.reload.omdb_payload).to include("Title" => "The Matrix", "Year" => "2003")
      expect(log.string).to include("movie tt0133093 (1999)", '"movie" "The Matrix" (2003)', "ratings not recorded")
    end

    it "accepts a year one year away (release dates differ between countries)" do
      importer.call(matrix, omdb_fixture("tt0133093").merge("Year" => "1998"), checked_at: checked_at)

      expect(matrix.title_sources.count).to eq(3)
    end

    it "takes the first year of a series' run" do
      importer.call(friends, omdb_fixture("tt0108778").merge("Year" => "1995–2004"), checked_at: checked_at)

      expect(friends.title_sources.count).to eq(1)
    end

    it "records nothing when OMDb's type is not the title's" do
      result = importer.call(friends, omdb_fixture("tt0133093").merge("Year" => "1994"), checked_at: checked_at)

      expect(result).to eq(:mismatched)
      expect(friends.title_sources).to be_empty
    end

    it "relies on the type alone when a year is missing" do
      undated = create_title(kind: "movie", imdb_id: "tt0133093", release_date: nil)

      expect(importer.call(undated, omdb_fixture("tt0133093"), checked_at: checked_at)).to eq(:imported)
      expect(importer.call(matrix, omdb_fixture("tt0133093").merge("Year" => "N/A"), checked_at: checked_at)).to eq(:imported)
    end

    it "drops the ratings recorded before and marks the title as checked" do
      importer.call(matrix, omdb_fixture("tt0133093"), checked_at: checked_at - 7.days)

      importer.call(matrix, omdb_fixture("tt0133093").merge("Year" => "2010"), checked_at: checked_at)

      expect(matrix.title_sources).to be_empty
      expect(matrix.reload.omdb_checked_at).to eq(checked_at)
    end
  end

  describe "#postpone" do
    it "keeps the ratings and marks the title as checked, to ask again in a week" do
      importer.call(matrix, omdb_fixture("tt0133093"), checked_at: checked_at - 7.days)

      expect(importer.postpone(matrix, checked_at: checked_at)).to eq(:failed)
      expect(matrix.title_sources.count).to eq(3)
      expect(matrix.reload).to have_attributes(omdb_checked_at: checked_at, omdb_payload: omdb_fixture("tt0133093"))
    end
  end

  describe "#not_found" do
    it "drops the OMDb ratings and marks the title as checked" do
      importer.call(matrix, omdb_fixture("tt0133093"), checked_at: checked_at - 7.days)

      expect(importer.not_found(matrix, checked_at: checked_at)).to eq(:not_found)
      expect(matrix.title_sources).to be_empty
      expect(matrix.reload).to have_attributes(omdb_checked_at: checked_at, omdb_payload: nil)
    end
  end
end
