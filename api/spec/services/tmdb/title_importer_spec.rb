require "rails_helper"

RSpec.describe Tmdb::TitleImporter do
  let(:importer) { described_class.new }
  let(:synced_at) { Time.zone.local(2026, 12, 20, 4, 0) }
  let(:matrix) { tmdb_fixture("movie_603") }
  let(:friends) { tmdb_fixture("tv_1668") }

  describe "a new film" do
    it "creates the title with its details, the raw response and the sync time" do
      expect(importer.call("movie", matrix, synced_at: synced_at)).to eq(:created)

      title = Title.find_by!(tmdb_id: 603, kind: "movie")
      expect(title).to have_attributes(
        title: "Matrix", original_title: "The Matrix", release_date: Date.new(1999, 3, 31),
        imdb_id: "tt0133093", poster_path: matrix["poster_path"], overview: matrix["overview"],
        popularity: matrix["popularity"], tmdb_payload: matrix, synced_at: synced_at
      )
    end

    it "links its genres in TMDB order, named in French" do
      importer.call("movie", matrix)

      expect(Title.last.genres.map(&:name)).to eq([ "Action", "Science-Fiction" ])
    end

    it "links its keywords" do
      importer.call("movie", matrix)

      expect(Title.last.keywords.map(&:name)).to contain_exactly("man vs machine", "martial arts", "fortune teller")
    end
  end

  describe "platforms" do
    it "records where the title can be watched in France, from the sync day" do
      importer.call("series", friends, synced_at: synced_at)

      availabilities = Title.last.availabilities.includes(:platform).map { |a| [ a.platform.name, a.offer_type, a.available_from ] }
      expect(availabilities).to contain_exactly(
        [ "Netflix", "flatrate", Date.new(2026, 12, 20) ], [ "Molotov TV", "flatrate", Date.new(2026, 12, 20) ],
        [ "TF1+", "ads", Date.new(2026, 12, 20) ]
      )
    end

    it "groups HBO Max and its Amazon channel under HBO Max" do
      importer.call("movie", matrix, synced_at: synced_at)

      expect(Title.last.platform_offers.map { |offer| offer.platform.name }).to eq([ "HBO Max" ])
    end

    it "rolls the title back when its platforms cannot be saved" do
      availability_sync = instance_double(Tmdb::AvailabilitySync)
      allow(availability_sync).to receive(:call).and_raise(ActiveRecord::RecordInvalid)

      expect { described_class.new(availability_sync: availability_sync).call("movie", matrix) }.to raise_error(ActiveRecord::RecordInvalid)
      expect(Title.count).to eq(0)
    end
  end

  describe "a new series" do
    it "reads the series fields (name, first air date) and the keywords listed under results" do
      importer.call("series", friends)

      title = Title.find_by!(tmdb_id: 1668, kind: "series")
      expect(title).to have_attributes(title: "Friends", original_title: "Friends", release_date: Date.new(1994, 9, 22))
      expect(title.genres.map(&:name)).to eq([ "Comédie" ])
      expect(title.keywords.map(&:name)).to contain_exactly("new york city", "roommates", "friendship")
    end
  end

  describe "a title already in the catalogue" do
    before { importer.call("movie", matrix, synced_at: synced_at - 1.day) }

    it "updates it in place instead of creating a duplicate" do
      result = importer.call("movie", matrix.merge("popularity" => 99.5), synced_at: synced_at)

      expect(result).to eq(:updated)
      expect(Title.count).to eq(1)
      expect(Title.last).to have_attributes(popularity: 99.5, synced_at: synced_at)
    end

    it "replaces its genres and keywords with the new ones" do
      changed = matrix.merge(
        "genres" => [ { "id" => 878, "name" => "Science-Fiction" } ],
        "keywords" => { "keywords" => [ { "id" => 4565, "name" => "dystopia" } ] }
      )

      importer.call("movie", changed)

      expect(Title.last.genres.map(&:name)).to eq([ "Science-Fiction" ])
      expect(Title.last.keywords.map(&:name)).to eq([ "dystopia" ])
    end

    it "renames a genre when TMDB renames it" do
      importer.call("movie", matrix.merge("genres" => [ { "id" => 28, "name" => "Action !" } ]))

      expect(Genre.find_by!(tmdb_id: 28).name).to eq("Action !")
    end
  end

  it "shares a genre between titles instead of duplicating it" do
    importer.call("movie", matrix)
    importer.call("movie", matrix.merge("id" => 604, "genres" => [ { "id" => 28, "name" => "Action" } ]))

    expect(Genre.where(tmdb_id: 28).count).to eq(1)
    expect(Genre.find_by!(tmdb_id: 28).titles.count).to eq(2)
  end

  it "keeps a film and a series with the same TMDB id apart" do
    importer.call("movie", matrix)
    importer.call("series", friends.merge("id" => 603))

    expect(Title.where(tmdb_id: 603).pluck(:kind)).to contain_exactly("movie", "series")
  end

  describe "missing or odd values from TMDB" do
    it "stores nil for an empty release date, poster or overview" do
      importer.call("movie", matrix.merge("release_date" => "", "poster_path" => nil, "overview" => ""))

      expect(Title.last).to have_attributes(release_date: nil, poster_path: nil, overview: nil)
    end

    it "drops a missing or malformed IMDb id instead of failing" do
      importer.call("movie", matrix.merge("external_ids" => { "imdb_id" => "" }))
      importer.call("movie", matrix.merge("id" => 604, "external_ids" => { "imdb_id" => "0133093" }))

      expect(Title.pluck(:imdb_id)).to eq([ nil, nil ])
    end

    it "logs a malformed IMDb id, since the title will get no OMDb ratings" do
      allow(Rails.logger).to receive(:warn)

      importer.call("movie", matrix.merge("external_ids" => { "imdb_id" => "0133093" }))

      expect(Rails.logger).to have_received(:warn).with(/603: malformed IMDb id "0133093" dropped/)
    end

    it "does not log a missing IMDb id" do
      allow(Rails.logger).to receive(:warn)

      importer.call("movie", matrix.merge("external_ids" => { "imdb_id" => nil }))

      expect(Rails.logger).not_to have_received(:warn)
    end

    it "creates a genre it did not know yet without kinds, and leaves the kinds of a known genre alone" do
      Genre.create!(tmdb_id: 28, name: "Action", kinds: [ "movie" ])

      importer.call("movie", matrix.merge("genres" => [ { "id" => 28, "name" => "Action" }, { "id" => 1, "name" => "Nouveau" } ]))

      expect(Genre.order(:tmdb_id).pluck(:tmdb_id, :kinds)).to eq([ [ 1, [] ], [ 28, [ "movie" ] ] ])
    end

    it "imports a title without genres or keywords" do
      importer.call("movie", matrix.except("genres", "keywords"))

      expect(Title.last.genres).to be_empty
      expect(Title.last.keywords).to be_empty
    end

    it "rolls everything back when the title is invalid" do
      expect { importer.call("movie", matrix.merge("title" => "")) }.to raise_error(ActiveRecord::RecordInvalid)

      expect(Title.count).to eq(0)
    end
  end

  describe "TMDB rating" do
    def tmdb_rating
      Title.last.title_sources.find_by(source: "tmdb")
    end

    it "records the TMDB rating on a 0-100 scale, with its votes and the sync time" do
      importer.call("movie", matrix, synced_at: synced_at)

      expect(tmdb_rating).to have_attributes(
        raw_value: "8.268", score: 82.68, votes_count: 29_560, fetched_at: synced_at,
        payload: { "vote_average" => 8.268, "vote_count" => 29_560 }
      )
    end

    it "updates it at the next sync" do
      importer.call("movie", matrix)
      importer.call("movie", matrix.merge("vote_average" => 8.3, "vote_count" => 29_600))

      expect(tmdb_rating).to have_attributes(score: 83.0, votes_count: 29_600)
    end

    it "records no rating for a title without votes, and drops the previous one" do
      importer.call("movie", matrix)
      importer.call("movie", matrix.merge("vote_average" => 0, "vote_count" => 0))

      expect(tmdb_rating).to be_nil
    end

    it "leaves the OMDb ratings alone" do
      importer.call("movie", matrix)
      TitleSource.record(Title.last, %w[imdb], { "imdb" => { raw_value: "8.7", score: 87.0 } }, fetched_at: synced_at)

      importer.call("movie", matrix)

      expect(Title.last.title_sources.pluck(:source)).to contain_exactly("imdb", "tmdb")
    end
  end

  describe "IMDb id changed by TMDB" do
    let(:checked_at) { Time.zone.local(2026, 12, 15, 5, 0) }

    def rated_matrix
      importer.call("movie", matrix)
      title = Title.last
      Omdb::RatingsImporter.new.call(title, omdb_fixture("tt0133093"), checked_at: checked_at)
      title.reload
    end

    it "drops the OMDb ratings when TMDB drops the IMDb id" do
      title = rated_matrix

      importer.call("movie", matrix.merge("external_ids" => { "imdb_id" => nil }), synced_at: synced_at)

      expect(title.reload).to have_attributes(imdb_id: nil, omdb_checked_at: nil, omdb_payload: nil)
      expect(title.title_sources.pluck(:source)).to eq([ "tmdb" ])
    end

    it "drops the OMDb ratings when TMDB fixes the IMDb id, so that the title is asked about first" do
      title = rated_matrix
      other = create_title(imdb_id: "tt0000002", omdb_checked_at: checked_at - 30.days)

      importer.call("movie", matrix.merge("external_ids" => { "imdb_id" => "tt0000001" }), synced_at: synced_at)

      expect(title.reload).to have_attributes(imdb_id: "tt0000001", omdb_checked_at: nil, omdb_payload: nil)
      expect(title.title_sources.pluck(:source)).to eq([ "tmdb" ])
      expect(other.reload.omdb_checked_at).to eq(checked_at - 30.days)
    end

    it "keeps the OMDb ratings when the IMDb id stays the same" do
      title = rated_matrix

      importer.call("movie", matrix, synced_at: synced_at)

      expect(title.reload.omdb_checked_at).to eq(checked_at)
      expect(title.title_sources.count).to eq(4)
    end
  end
end
