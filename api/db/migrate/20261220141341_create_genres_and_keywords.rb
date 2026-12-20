class CreateGenresAndKeywords < ActiveRecord::Migration[8.1]
  def change
    # TMDB genre ids are shared by films and series when the genre is the same (18 = Drame for both);
    # series-only genres have their own ids (10759 = Action & Adventure).
    create_table :genres do |t|
      t.integer :tmdb_id, null: false, index: { unique: true }
      t.string :name, null: false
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
