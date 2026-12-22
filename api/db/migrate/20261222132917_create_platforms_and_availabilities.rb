class CreatePlatformsAndAvailabilities < ActiveRecord::Migration[8.1]
  def change
    # A TMDB watch provider (JustWatch data). Variants of one platform ("Netflix Standard with Ads",
    # "HBO Max Amazon Channel") keep their own row and point to their main platform; a main platform has none.
    create_table :platforms do |t|
      t.integer :tmdb_provider_id, null: false, index: { unique: true }
      t.string :name, null: false
      # Readable and stable id for URLs (?platform=canal-plus): set once from the name, kept if TMDB renames the platform.
      t.string :slug, null: false, index: { unique: true }
      t.string :logo_path
      t.integer :display_priority # TMDB's order for France: lower comes first
      t.references :main_platform, foreign_key: { to_table: :platforms }
      t.timestamps
    end

    # One period during which a title is offered on a platform (the real variant) with one kind of offer.
    # A departure closes the period (available_until); a return opens a new one.
    create_table :availabilities do |t|
      t.references :title, null: false, foreign_key: { on_delete: :cascade }
      t.references :platform, null: false, foreign_key: true
      t.string :region, null: false
      t.string :offer_type, null: false
      t.date :available_from, null: false
      t.date :available_until
      t.timestamps

      t.check_constraint "offer_type IN ('flatrate', 'free', 'ads', 'rent', 'buy')", name: "availabilities_offer_type_check"
      t.check_constraint "available_until IS NULL OR available_until >= available_from", name: "availabilities_period_check"
      # At most one open period per title, platform, region and offer.
      t.index [ :title_id, :platform_id, :region, :offer_type ], unique: true, where: "available_until IS NULL",
        name: "index_availabilities_open_unique"
    end
  end
end
