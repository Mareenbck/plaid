class CreateGenresAndKeywords < ActiveRecord::Migration[8.1]
  def change
    # One row per TMDB genre: TMDB gives the same id to a genre shared by films and series (18 = Drame for both)
    # and its own id to a kind-specific one (10759 = Action & Adventure, series only).
    # `kinds` says which kinds TMDB offers the genre for, from its official genre lists.
    create_table :genres do |t|
      t.integer :tmdb_id, null: false, index: { unique: true }
      t.string :name, null: false
      t.string :kinds, array: true, null: false, default: []
      t.timestamps
    end

    create_table :keywords do |t|
      t.integer :tmdb_id, null: false, index: { unique: true }
      t.string :name, null: false
      t.timestamps
    end

    # `position` keeps TMDB's order: the first genre is the main one.
    create_table :title_genres do |t|
      t.references :title, null: false, foreign_key: { on_delete: :cascade }
      t.references :genre, null: false, foreign_key: true
      t.integer :position, null: false
      t.index [ :title_id, :genre_id ], unique: true
    end

    create_table :title_keywords do |t|
      t.references :title, null: false, foreign_key: { on_delete: :cascade }
      t.references :keyword, null: false, foreign_key: true
      t.index [ :title_id, :keyword_id ], unique: true
    end
  end
end
