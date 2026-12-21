require "net/http"

# Thin client for the TMDB API (https://developer.themoviedb.org/reference), on Net::HTTP.
# Retries network errors, 429 and 5xx with a growing delay, and keeps a low request rate.
class TmdbClient
  BASE_URL = "https://api.themoviedb.org/3".freeze
  LANGUAGE = "fr-FR".freeze

  MAX_ATTEMPTS = 4
  MIN_INTERVAL = 0.05 # seconds between two requests: about 20 requests per second, well under TMDB's limit
  RETRYABLE_STATUSES = [ 429, 500, 502, 503, 504 ].freeze
  NETWORK_ERRORS = [
    Net::OpenTimeout, Net::ReadTimeout, Errno::ECONNRESET, Errno::ECONNREFUSED, EOFError, SocketError, OpenSSL::SSL::SSLError
  ].freeze

  Error = Class.new(StandardError)
  # The token is missing or rejected: every following request would fail too, so the sync must stop.
  AuthenticationError = Class.new(Error)
  NotFoundError = Class.new(Error)

  class RetryableError < Error
    attr_reader :retry_after

    def initialize(message, retry_after: nil)
      super(message)
      @retry_after = retry_after
    end
  end

  # `kind` is TMDB's: "movie" or "tv".
  def initialize(token: Rails.application.credentials.dig(:tmdb, :read_access_token), sleeper: Kernel.method(:sleep))
    raise AuthenticationError, "TMDB token missing: set tmdb.read_access_token in credentials" if token.blank?

    @token = token
    @sleeper = sleeper
    @last_request_at = nil
  end

  def trending(kind, page: 1)
    get("/trending/#{kind}/week", page: page)
  end

  def discover(kind, params)
    get("/discover/#{kind}", params)
  end

  # The official genre list of a kind, named in French.
  def genres(kind)
    get("/genre/#{kind}/list").fetch("genres")
  end

  # One call per title: details, IMDb id, keywords and watch providers.
  def details(kind, tmdb_id)
    get("/#{kind}/#{tmdb_id}", append_to_response: "external_ids,keywords,watch/providers")
  end

  private

  def get(path, params = {})
    attempts = 0
    begin
      attempts += 1
      parse(path, request(path, params))
    rescue RetryableError, *NETWORK_ERRORS => error
      raise Error, "TMDB #{path} failed after #{attempts} attempts: #{error.message}" if attempts >= MAX_ATTEMPTS

      @sleeper.call(retry_delay(error, attempts))
      retry
    end
  end

  def request(path, params)
    throttle
    uri = URI("#{BASE_URL}#{path}")
    uri.query = URI.encode_www_form(params.merge(language: LANGUAGE))
    http_request = Net::HTTP::Get.new(uri, "Authorization" => "Bearer #{@token}", "Accept" => "application/json")
    Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 15) { |http| http.request(http_request) }
  end

  def parse(path, response)
    case response
    when Net::HTTPSuccess then JSON.parse(response.body)
    when Net::HTTPUnauthorized then raise AuthenticationError, "TMDB rejected the token (401): check tmdb.read_access_token"
    when Net::HTTPNotFound then raise NotFoundError, "TMDB #{path} not found (404)"
    else
      status = response.code.to_i
      raise Error, "TMDB #{path} returned #{status}" unless RETRYABLE_STATUSES.include?(status)

      raise RetryableError.new("TMDB #{path} returned #{status}", retry_after: response["Retry-After"]&.to_i)
    end
  end

  # 1 s, 2 s, 4 s… unless TMDB says how long to wait.
  def retry_delay(error, attempts)
    retry_after = error.respond_to?(:retry_after) ? error.retry_after : nil
    retry_after&.positive? ? retry_after : 2**(attempts - 1)
  end

  def throttle
    now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    wait = @last_request_at && (MIN_INTERVAL - (now - @last_request_at))
    @sleeper.call(wait) if wait&.positive?
    @last_request_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  end
end
