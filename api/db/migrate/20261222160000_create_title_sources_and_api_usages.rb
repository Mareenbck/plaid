class CreateTitleSourcesAndApiUsages < ActiveRecord::Migration[8.1]
  def change
    # One rating of a title from one source, as received and on a 0-100 scale, with the part of the raw response it
    # comes from (the whole responses are on titles: tmdb_payload, omdb_payload).
    create_table :title_sources do |t|
      t.references :title, null: false, foreign_key: { on_delete: :cascade }
      t.string :source, null: false
      t.string :raw_value, null: false # "8.8", "86%", "74": the rating as the source wrote it
      t.float :score, null: false
      t.integer :votes_count # IMDb and TMDB only
      t.datetime :fetched_at, null: false
      t.jsonb :payload, null: false, default: {}
      t.timestamps

      t.index [ :title_id, :source ], unique: true
      t.check_constraint "source IN ('tmdb', 'imdb', 'rotten_tomatoes', 'metacritic')", name: "title_sources_source_check"
      t.check_constraint "score >= 0 AND score <= 100", name: "title_sources_score_check"
    end

    # Requests made to a rate-limited API, per day: the OMDb quota is counted here before each call.
    create_table :api_usages do |t|
      t.string :provider, null: false
      t.date :day, null: false
      t.integer :requests_count, null: false, default: 0
      t.timestamps

      t.index [ :provider, :day ], unique: true
    end

    # Last time OMDb was asked about the title, whatever the answer: a title without ratings is not asked every night.
    add_column :titles, :omdb_checked_at, :datetime
    # Last OMDb record of the title's IMDb id, kept even when it gave no rating or was not this title's: ratings can be
    # computed again, and a rejection checked, without spending quota. Empty when OMDb does not know the IMDb id.
    add_column :titles, :omdb_payload, :jsonb
  end
end
