# Demo data for development only. `db:prepare` runs the seeds whenever it creates a database, so without this guard
# they would land in production (`bin/docker-entrypoint`) and in the test database on CI, where specs expect it empty.
# Production gets its titles from the TMDB sync (ticket 1.2).
return unless Rails.env.development?

# Idempotent: `bin/rails db:seed` can be run again at any time.
# The titles are real TMDB titles (from spike 1.0), so the daily TMDB sync updates them in place.
demo_titles = JSON.parse(Rails.root.join("db/seeds/demo_titles.json").read)

demo_titles.each do |attributes|
  title = Title.find_or_initialize_by(tmdb_id: attributes.fetch("tmdb_id"), kind: attributes.fetch("kind"))
  title.update!(attributes.except("tmdb_id", "kind"))
end

puts "Demo catalogue: #{demo_titles.size} titles"
