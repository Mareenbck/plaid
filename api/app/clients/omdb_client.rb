require "net/http"

# Thin client for the OMDb API (https://www.omdbapi.com/), on Net::HTTP.
#
# Quota: the free plan allows 1,000 requests a day. Every request, retries included, is first reserved in ApiUsage
# against a budget of 900, which leaves room for manual tries; past it, nothing is sent and QuotaReached is raised.
#
# Secret: the API key travels in the query string. The URL is therefore never put in a message, and any message
# that could carry the key (network errors) is filtered.
class OmdbClient
  BASE_URL = "https://www.omdbapi.com/".freeze
  PROVIDER = "omdb".freeze
  DAILY_BUDGET = 900

  MAX_ATTEMPTS = 3
  RETRYABLE_STATUSES = [ 500, 502, 503, 504 ].freeze
  NETWORK_ERRORS = [
    Net::OpenTimeout, Net::ReadTimeout, Errno::ECONNRESET, Errno::ECONNREFUSED, EOFError, SocketError, OpenSSL::SSL::SSLError
  ].freeze

  Error = Class.new(StandardError)
  # The key is missing or rejected: every following request would fail too.
  AuthenticationError = Class.new(Error)
  # Our daily budget is spent, or OMDb says its own limit is reached: nothing more today.
  QuotaReached = Class.new(Error)
  # OMDb does not know this IMDb id: a real absence.
  NotFoundError = Class.new(Error)
  # OMDb answered with an error about this title ("Error getting data."): a failure, not an absence. It can last
  # for weeks on the same title (spike 1.0).
  TitleError = Class.new(Error)
  RetryableError = Class.new(Error)

  def initialize(api_key: Rails.application.credentials.dig(:omdb, :api_key), daily_budget: DAILY_BUDGET,
    sleeper: Kernel.method(:sleep))
    raise AuthenticationError, "OMDb key missing: set omdb.api_key in credentials" if api_key.blank?

    @api_key = api_key
    @daily_budget = daily_budget
    @sleeper = sleeper
  end

  # The key must not show up in an error report either.
  def inspect
    "#<#{self.class.name}>"
  end

  # Requests left today within the budget.
  def remaining_today
    [ @daily_budget - ApiUsage.used(PROVIDER), 0 ].max
  end

  # The OMDb record of an IMDb id ("tt0133093"), as a Hash with "Response" => "True".
  def title(imdb_id)
    raise ArgumentError, "invalid IMDb id #{imdb_id.inspect}" unless imdb_id.to_s.match?(Title::IMDB_ID_FORMAT)

    attempts = 0
    begin
      attempts += 1
      parse(imdb_id, request(imdb_id))
    rescue RetryableError, *NETWORK_ERRORS => error
      raise Error, "OMDb #{imdb_id} failed after #{attempts} attempts: #{filter(error.message)}" if attempts >= MAX_ATTEMPTS

      @sleeper.call(2**(attempts - 1))
      retry
    end
  end

  private

  def request(imdb_id)
    raise QuotaReached, "OMDb daily budget of #{@daily_budget} requests reached" unless ApiUsage.reserve(PROVIDER, limit: @daily_budget)

    uri = URI(BASE_URL)
    uri.query = URI.encode_www_form(i: imdb_id, apikey: @api_key)
    Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 15) do |http|
      http.request(Net::HTTP::Get.new(uri, "Accept" => "application/json"))
    end
  end

  # OMDb answers most failures with { "Response": "False", "Error": "..." }, with a 200 or a 401.
  def parse(imdb_id, response)
    status = response.code.to_i
    raise RetryableError, "OMDb #{imdb_id} returned #{status}" if RETRYABLE_STATUSES.include?(status)

    body = parse_json(imdb_id, response)
    return body if body["Response"] == "True"

    raise error_for(imdb_id, body["Error"].to_s, status)
  end

  def parse_json(imdb_id, response)
    body = JSON.parse(response.body.to_s)
    body.is_a?(Hash) ? body : raise(Error, "OMDb #{imdb_id} returned an unexpected body")
  rescue JSON::ParserError
    raise Error, "OMDb #{imdb_id} returned #{response.code} without JSON"
  end

  def error_for(imdb_id, message, status)
    case message
    when /limit reached/i then QuotaReached.new("OMDb says its daily limit is reached (#{message})")
    when /api key/i then AuthenticationError.new("OMDb rejected the key (#{message}): check omdb.api_key")
    when /not found|incorrect imdb id/i then NotFoundError.new("OMDb does not know #{imdb_id} (#{message})")
    else TitleError.new("OMDb #{imdb_id} returned #{status}: #{message.presence || 'no error message'}")
    end
  end

  def filter(message)
    message.to_s.gsub(@api_key, "[FILTERED]")
  end
end
