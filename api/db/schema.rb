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

ActiveRecord::Schema[8.1].define(version: 2026_12_22_160000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "api_usages", force: :cascade do |t|
    t.string "provider", null: false
    t.date "day", null: false
    t.integer "requests_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["provider", "day"], name: "index_api_usages_on_provider_and_day", unique: true
  end

  create_table "availabilities", force: :cascade do |t|
    t.bigint "title_id", null: false
    t.bigint "platform_id", null: false
    t.string "region", null: false
    t.string "offer_type", null: false
    t.date "available_from", null: false
    t.date "available_until"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["platform_id"], name: "index_availabilities_on_platform_id"
    t.index ["title_id", "platform_id", "region", "offer_type"], name: "index_availabilities_open_unique", unique: true, where: "(available_until IS NULL)"
    t.index ["title_id"], name: "index_availabilities_on_title_id"
    t.check_constraint "available_until IS NULL OR available_until >= available_from", name: "availabilities_period_check"
    t.check_constraint "offer_type::text = ANY (ARRAY['flatrate'::character varying::text, 'free'::character varying::text, 'ads'::character varying::text, 'rent'::character varying::text, 'buy'::character varying::text])", name: "availabilities_offer_type_check"
  end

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

  create_table "platforms", force: :cascade do |t|
    t.integer "tmdb_provider_id", null: false
    t.string "name", null: false
    t.string "slug", null: false
    t.string "logo_path"
    t.integer "display_priority"
    t.bigint "main_platform_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["main_platform_id"], name: "index_platforms_on_main_platform_id"
    t.index ["slug"], name: "index_platforms_on_slug", unique: true
    t.index ["tmdb_provider_id"], name: "index_platforms_on_tmdb_provider_id", unique: true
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

  create_table "title_sources", force: :cascade do |t|
    t.bigint "title_id", null: false
    t.string "source", null: false
    t.string "raw_value", null: false
    t.float "score", null: false
    t.integer "votes_count"
    t.datetime "fetched_at", null: false
    t.jsonb "payload", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["title_id", "source"], name: "index_title_sources_on_title_id_and_source", unique: true
    t.index ["title_id"], name: "index_title_sources_on_title_id"
    t.check_constraint "score >= 0::double precision AND score <= 100::double precision", name: "title_sources_score_check"
    t.check_constraint "source::text = ANY (ARRAY['tmdb'::character varying, 'imdb'::character varying, 'rotten_tomatoes'::character varying, 'metacritic'::character varying]::text[])", name: "title_sources_source_check"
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
    t.datetime "omdb_checked_at"
    t.jsonb "omdb_payload"
    t.index ["imdb_id"], name: "index_titles_on_imdb_id"
    t.index ["kind", "popularity"], name: "index_titles_on_kind_and_popularity"
    t.index ["tmdb_id", "kind"], name: "index_titles_on_tmdb_id_and_kind", unique: true
    t.check_constraint "kind::text = ANY (ARRAY['movie'::character varying::text, 'series'::character varying::text])", name: "titles_kind_check"
  end

  add_foreign_key "availabilities", "platforms"
  add_foreign_key "availabilities", "titles", on_delete: :cascade
  add_foreign_key "platforms", "platforms", column: "main_platform_id"
  add_foreign_key "title_genres", "genres"
  add_foreign_key "title_genres", "titles", on_delete: :cascade
  add_foreign_key "title_keywords", "keywords"
  add_foreign_key "title_keywords", "titles", on_delete: :cascade
  add_foreign_key "title_sources", "titles", on_delete: :cascade
end
