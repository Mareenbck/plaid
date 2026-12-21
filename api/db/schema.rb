# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_20_141341) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "genres", force: :cascade do |t|
    t.integer "tmdb_id", null: false
    t.string "name", null: false
    t.string "kinds", default: [], null: false, array: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tmdb_id"], name: "index_genres_on_tmdb_id", unique: true
  end

  create_table "keywords", force: :cascade do |t|
    t.integer "tmdb_id", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tmdb_id"], name: "index_keywords_on_tmdb_id", unique: true
  end

  create_table "title_genres", force: :cascade do |t|
    t.bigint "title_id", null: false
    t.bigint "genre_id", null: false
    t.integer "position", null: false
    t.index ["genre_id"], name: "index_title_genres_on_genre_id"
    t.index ["title_id", "genre_id"], name: "index_title_genres_on_title_id_and_genre_id", unique: true
    t.index ["title_id"], name: "index_title_genres_on_title_id"
  end

  create_table "title_keywords", force: :cascade do |t|
    t.bigint "title_id", null: false
    t.bigint "keyword_id", null: false
    t.index ["keyword_id"], name: "index_title_keywords_on_keyword_id"
    t.index ["title_id", "keyword_id"], name: "index_title_keywords_on_title_id_and_keyword_id", unique: true
    t.index ["title_id"], name: "index_title_keywords_on_title_id"
  end

  create_table "titles", force: :cascade do |t|
    t.integer "tmdb_id", null: false
    t.string "kind", null: false
    t.string "imdb_id"
    t.string "title", null: false
    t.string "original_title"
    t.date "release_date"
    t.string "poster_path"
    t.text "overview"
    t.float "popularity", default: 0.0, null: false
    t.jsonb "tmdb_payload", default: {}, null: false
    t.datetime "synced_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["imdb_id"], name: "index_titles_on_imdb_id"
    t.index ["kind", "popularity"], name: "index_titles_on_kind_and_popularity"
    t.index ["tmdb_id", "kind"], name: "index_titles_on_tmdb_id_and_kind", unique: true
    t.check_constraint "kind::text = ANY (ARRAY['movie'::character varying, 'series'::character varying]::text[])", name: "titles_kind_check"
  end

  add_foreign_key "title_genres", "genres"
  add_foreign_key "title_genres", "titles", on_delete: :cascade
  add_foreign_key "title_keywords", "keywords"
  add_foreign_key "title_keywords", "titles", on_delete: :cascade
end
