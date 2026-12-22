namespace :omdb do
  desc "Fetch OMDb ratings now (same as the nightly EnrichOmdbJob, within what is left of today's 900-request budget)"
  task enrich: :environment do
    puts "OMDb enrichment: #{EnrichOmdbJob.perform_now}"
  end
end
