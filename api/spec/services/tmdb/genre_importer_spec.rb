require "rails_helper"

RSpec.describe Tmdb::GenreImporter do
  let(:importer) { described_class.new }
  let(:lists) { { "movie" => tmdb_fixture("genres_movie")["genres"], "series" => tmdb_fixture("genres_tv")["genres"] } }

  it "stores every genre once, with the kinds TMDB offers it for" do
    count = importer.call(lists)

    expect(count).to eq(27)
    expect(Genre.find_by(tmdb_id: 28)).to have_attributes(name: "Action", kinds: [ "movie" ])
    expect(Genre.find_by(tmdb_id: 10759)).to have_attributes(name: "Action & Adventure", kinds: [ "series" ])
    expect(Genre.find_by(tmdb_id: 18)).to have_attributes(name: "Drame", kinds: %w[movie series])
  end

  it "is safe to run again" do
    importer.call(lists)

    expect { importer.call(lists) }.not_to change(Genre, :count)
  end

  it "renames a genre and updates its kinds when TMDB changes them" do
    importer.call(lists)

    importer.call("movie" => [ { "id" => 10768, "name" => "Guerre & Politique" } ], "series" => [])

    expect(Genre.find_by(tmdb_id: 10768)).to have_attributes(name: "Guerre & Politique", kinds: [ "movie" ])
  end

  it "completes a genre first created by a title import" do
    Genre.create!(tmdb_id: 18, name: "Drame")

    importer.call(lists)

    expect(Genre.find_by(tmdb_id: 18).kinds).to eq(%w[movie series])
  end

  it "does nothing with empty lists" do
    expect(importer.call("movie" => [], "series" => [])).to eq(0)
    expect(Genre.count).to eq(0)
  end
end
