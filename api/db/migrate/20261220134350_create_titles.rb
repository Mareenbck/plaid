class CreateTitles < ActiveRecord::Migration[8.1]
  def change
    create_table :titles do |t|
      t.integer :tmdb_id, null: false
      t.string :kind, null: false
      t.string :imdb_id
      t.string :title, null: false
      t.string :original_title
      t.date :release_date
      t.string :poster_path
      t.text :overview
      t.float :popularity, null: false, default: 0
      t.jsonb :tmdb_payload, null: false, default: {}
      t.datetime :synced_at

      t.timestamps
    end

    add_index :titles, [ :tmdb_id, :kind ], unique: true
    add_index :titles, :imdb_id
    add_index :titles, [ :kind, :popularity ]
    add_check_constraint :titles, "kind IN ('movie', 'series')", name: "titles_kind_check"
  end
end
