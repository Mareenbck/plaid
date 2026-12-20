require "json"
require "net/http"

module Spikes
  # Spike 1.0: measures what TMDB and OMDb really provide on a sample of titles available in France.
  # Run with `bin/rails spikes:catalog_coverage`. Costs about 60 TMDB requests and 50 OMDb requests.
  # Raw responses are written to tmp/spikes/ for manual analysis; the summary goes to stdout as Markdown.
  class CatalogCoverage
    TMDB_API = "https://api.themoviedb.org/3".freeze
    OMDB_API = "https://www.omdbapi.com/".freeze
    # Offers included in a subscription, free or with ads: the only ones the sample and the coverage count.
    INCLUDED_OFFER_TYPES = %w[flatrate free ads].freeze
    PAID_OFFER_TYPES = %w[rent buy].freeze
    OFFER_TYPES = (INCLUDED_OFFER_TYPES + PAID_OFFER_TYPES).freeze

    # Per kind: popular titles, mid-popularity titles and older titles, to avoid a sample of blockbusters only.
    SAMPLE = [
      { label: "popular", count: 15, params: { sort_by: "popularity.desc", page: 1 } },
      { label: "mid-popularity", count: 5, params: { sort_by: "popularity.desc", page: 15 } },
      { label: "older", count: 5, params: { sort_by: "vote_count.desc", page: 1, before: "2005-12-31" } }
    ].freeze

    KINDS = {
      movie: { omdb_type: "movie", date_field: "release_date", before_param: "primary_release_date.lte" },
      tv: { omdb_type: "series", date_field: "first_air_date", before_param: "first_air_date.lte" }
    }.freeze

    def initialize(output_dir: Rails.root.join("tmp/spikes"), io: $stdout)
      @output_dir = output_dir
      @io = io
      @tmdb_token = Rails.application.credentials.dig(:tmdb, :read_access_token) || raise("Missing tmdb.read_access_token")
      @omdb_key = Rails.application.credentials.dig(:omdb, :api_key) || raise("Missing omdb.api_key")
    end

    def run
      FileUtils.mkdir_p(@output_dir)
      rows = KINDS.keys.flat_map { |kind| sample(kind).map { |tmdb_id, segment| measure(kind, tmdb_id, segment) } }
      File.write(@output_dir.join("rows.json"), JSON.pretty_generate(rows))
      report(rows)
    end

    private

    def sample(kind)
      seen = {}
      SAMPLE.each do |segment|
        params = discover_params(kind, segment[:params])
        results = tmdb_get("/discover/#{kind}", params).fetch("results")
        results.reject { |result| seen.key?(result["id"]) }.first(segment[:count]).each do |result|
          seen[result["id"]] = segment[:label]
        end
      end
      seen
    end

    def discover_params(kind, params)
      base = { watch_region: "FR", with_watch_monetization_types: INCLUDED_OFFER_TYPES.join("|"), language: "fr-FR",
               sort_by: params[:sort_by], page: params[:page] }
      base["vote_count.gte"] = 50 if params[:sort_by] == "vote_count.desc"
      base[KINDS.dig(kind, :before_param)] = params[:before] if params[:before]
      base
    end

    def measure(kind, tmdb_id, segment)
      details = tmdb_get("/#{kind}/#{tmdb_id}", language: "fr-FR", append_to_response: "external_ids,keywords,watch/providers")
      imdb_id = details.dig("external_ids", "imdb_id").presence
      omdb = imdb_id ? omdb_get(imdb_id) : nil
      File.write(@output_dir.join("#{kind}-#{tmdb_id}.json"), JSON.pretty_generate(tmdb: details, omdb: omdb))

      tmdb_year = details[KINDS.dig(kind, :date_field)].to_s[0, 4].to_i
      omdb_found = omdb&.dig("Response") == "True"
      omdb_year = omdb_found ? omdb["Year"].to_s[0, 4].to_i : nil
      fr_providers = details.dig("watch/providers", "results", "FR") || {}

      {
        kind: kind,
        segment: segment,
        tmdb_id: tmdb_id,
        title: details["title"] || details["name"],
        original_title: details["original_title"] || details["original_name"],
        year: tmdb_year,
        seasons: details["number_of_seasons"],
        tmdb_vote_average: details["vote_average"],
        tmdb_vote_count: details["vote_count"],
        genres_count: details["genres"]&.size.to_i,
        keywords_count: (details.dig("keywords", "keywords") || details.dig("keywords", "results")).to_a.size,
        imdb_id: imdb_id,
        omdb_found: omdb_found,
        # OMDb reports failures with HTTP 200 and Response "False": keep the message to tell an error from a real absence.
        omdb_error: omdb && !omdb_found ? omdb["Error"] : nil,
        omdb_title: omdb_found ? omdb["Title"] : nil,
        omdb_type_match: omdb_found && omdb["Type"] == KINDS.dig(kind, :omdb_type),
        omdb_year_match: omdb_found && (omdb_year - tmdb_year).abs <= 1,
        imdb_rating: present_rating(omdb&.dig("imdbRating")),
        imdb_votes: omdb_found ? omdb["imdbVotes"].to_s.delete(",").to_i.nonzero? : nil,
        rotten_tomatoes: omdb&.dig("Ratings")&.find { |r| r["Source"] == "Rotten Tomatoes" }&.dig("Value"),
        metacritic: present_rating(omdb&.dig("Metascore")),
        providers: OFFER_TYPES.index_with { |offer| fr_providers.fetch(offer, []).map { |p| p["provider_name"] } }
      }
    end

    def present_rating(value)
      value.presence unless value == "N/A"
    end

    def report(rows)
      out = []
      out << "# Spike 1.0 : mesures brutes (#{Time.current.to_date})\n"
      KINDS.each_key do |kind|
        kind_rows = rows.select { |row| row[:kind] == kind }
        out << "## #{kind == :movie ? 'Films' : 'Séries'} (#{kind_rows.size} titres)\n"
        out << "| Mesure | Couverture |"
        out << "| --- | --- |"
        coverage(kind_rows).each { |label, value| out << "| #{label} | #{value} |" }
        out << ""
        out << "**Votes** (p10 / p25 / médiane / p75)\n"
        out.concat(votes(kind_rows, "tous"))
        out.concat(votes(kind_rows.reject { |row| row[:segment] == "older" }, "hors titres d'avant 2006"))
        out << ""
        out << "**Plateformes incluses les plus fréquentes** : #{top_providers(kind_rows)}\n"
        out << "**Correspondances OMDb à vérifier** :"
        suspicious = kind_rows.select { |row| row[:omdb_found] && !(row[:omdb_type_match] && row[:omdb_year_match]) }
        out << (suspicious.empty? ? "aucune" : suspicious.map { |row| "- #{row[:title]} (#{row[:year]}) → #{row[:omdb_title]}" })
        out << ""
        out << "**Erreurs OMDb** (à distinguer d'une absence réelle) :"
        errors = kind_rows.select { |row| row[:omdb_error] }
        out << (errors.empty? ? "aucune" : errors.map { |row| "- #{row[:title]} (#{row[:imdb_id]}) : #{row[:omdb_error]}" })
        out << ""
      end
      @io.puts(out.flatten.join("\n"))
    end

    def votes(rows, label)
      [
        "- TMDB (#{label}) : #{percentiles(rows.map { |row| row[:tmdb_vote_count] })}",
        "- IMDb (#{label}) : #{percentiles(rows.filter_map { |row| row[:imdb_votes] })}"
      ]
    end

    def coverage(rows)
      included = ->(row) { included_providers(row).any? }
      {
        "imdb_id présent" => share(rows) { |row| row[:imdb_id] },
        "Trouvé sur OMDb" => share(rows) { |row| row[:omdb_found] },
        "Type et année OMDb cohérents" => share(rows) { |row| row[:omdb_type_match] && row[:omdb_year_match] },
        "Note IMDb" => share(rows) { |row| row[:imdb_rating] },
        "Rotten Tomatoes" => share(rows) { |row| row[:rotten_tomatoes] },
        "Metacritic" => share(rows) { |row| row[:metacritic] },
        "RT ou Metacritic" => share(rows) { |row| row[:rotten_tomatoes] || row[:metacritic] },
        "Note TMDB (au moins 1 vote)" => share(rows) { |row| row[:tmdb_vote_count].to_i.positive? },
        "Genres" => share(rows) { |row| row[:genres_count].positive? },
        "Mots-clés" => share(rows) { |row| row[:keywords_count].positive? },
        "Plateforme incluse en FR (abonnement, gratuit, pub)" => share(rows, &included),
        "Location ou achat seulement" => share(rows) { |row| !included.call(row) && row[:providers].values_at(*PAID_OFFER_TYPES).flatten.any? }
      }
    end

    def share(rows)
      hits = rows.count { |row| yield(row) }
      "#{hits}/#{rows.size} (#{(100.0 * hits / rows.size).round} %)"
    end

    def percentiles(values)
      sorted = values.compact.sort
      return "aucune donnée" if sorted.empty?

      [ 0.10, 0.25, 0.50, 0.75 ].map { |p| sorted[((sorted.size - 1) * p).round] }.join(" / ")
    end

    def top_providers(rows)
      names = rows.flat_map { |row| included_providers(row) }
      names.tally.sort_by { |_name, count| -count }.first(12).map { |name, count| "#{name} (#{count})" }.join(", ")
    end

    def included_providers(row)
      row[:providers].values_at(*INCLUDED_OFFER_TYPES).flatten
    end

    def tmdb_get(path, params = {})
      uri = URI("#{TMDB_API}#{path}")
      uri.query = URI.encode_www_form(params)
      request = Net::HTTP::Get.new(uri, "Authorization" => "Bearer #{@tmdb_token}", "Accept" => "application/json")
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true) { |http| http.request(request) }
      raise "TMDB #{path} returned #{response.code}" unless response.is_a?(Net::HTTPSuccess)

      JSON.parse(response.body)
    end

    def omdb_get(imdb_id)
      uri = URI(OMDB_API)
      uri.query = URI.encode_www_form(i: imdb_id, apikey: @omdb_key)
      response = Net::HTTP.get_response(uri)
      # Never log the URL: it contains the API key.
      raise "OMDb returned #{response.code} for #{imdb_id}" unless response.is_a?(Net::HTTPSuccess)

      JSON.parse(response.body)
    end
  end
end
