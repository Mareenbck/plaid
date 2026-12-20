require "webmock/rspec"

# No spec may reach a real API (TMDB, OMDb…): every external call must be stubbed.
WebMock.disable_net_connect!(allow_localhost: true)
