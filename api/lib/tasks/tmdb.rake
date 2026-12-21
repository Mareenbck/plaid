namespace :tmdb do
  desc "Sync the catalogue from TMDB now (same as the nightly SyncTmdbJob, about 500 TMDB requests)"
  task sync: :environment do
    puts "TMDB sync: #{SyncTmdbJob.perform_now}"
  rescue SyncTmdbJob::AlreadyRunning => error
    abort error.message
  end
end
