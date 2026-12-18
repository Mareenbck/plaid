Rails.application.routes.draw do
  post "/graphql", to: "graphql#execute"

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Used by Kamal's proxy to know when a new version is ready.
  get "up" => "rails/health#show", as: :rails_health_check

  # Front-end (production): every other HTML page is the single-page app.
  root "spa#index"
  get "*path", to: "spa#index", constraints: ->(request) { request.format.html? }
end
