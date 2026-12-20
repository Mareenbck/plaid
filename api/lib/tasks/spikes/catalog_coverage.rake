namespace :spikes do
  desc "Spike 1.0: measure TMDB and OMDb coverage on 50 titles available in France (uses about 50 OMDb requests)"
  task catalog_coverage: :environment do
    Spikes::CatalogCoverage.new.run
  end
end
