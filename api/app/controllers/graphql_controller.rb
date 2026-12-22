# frozen_string_literal: true

class GraphqlController < ApplicationController
  # Raised when the client sends `variables` that cannot be read: a client error (400), not a server bug.
  class InvalidVariablesError < StandardError; end

  # The admin password can only be guessed a few times a minute per IP address (429 beyond). Only requests that send
  # it are counted: the public catalogue is not limited. Counted in Rails.cache, i.e. Solid Cache in production.
  rate_limit to: AdminAccess::ATTEMPTS_PER_MINUTE, within: 1.minute, name: "admin", only: :execute,
    if: -> { request.headers[AdminAccess::HEADER].present? }

  def execute
    variables = prepare_variables(params[:variables])
    query = params[:query]
    operation_name = params[:operationName]
    context = {
      admin: AdminAccess.granted?(request.headers[AdminAccess::HEADER])
    }
    result = PlaidSchema.execute(query, variables: variables, context: context, operation_name: operation_name)
    render json: result
  rescue InvalidVariablesError => e
    render json: { errors: [ { message: e.message } ] }, status: :bad_request
  rescue StandardError => e
    raise e unless Rails.env.development?
    handle_error_in_development(e)
  end

  private

  # Handle variables in form data, JSON body, or a blank value
  def prepare_variables(variables_param)
    case variables_param
    when String
      if variables_param.present?
        parse_json_variables(variables_param)
      else
        {}
      end
    when Hash
      variables_param
    when ActionController::Parameters
      variables_param.to_unsafe_hash # GraphQL-Ruby will validate name and type of incoming variables.
    when nil
      {}
    else
      raise InvalidVariablesError, "Invalid variables: expected a JSON object, got #{variables_param.class}"
    end
  end

  def parse_json_variables(json)
    parsed = JSON.parse(json)
    return parsed if parsed.is_a?(Hash)
    return {} if parsed.nil?

    raise InvalidVariablesError, "Invalid variables: expected a JSON object, got #{parsed.class}"
  rescue JSON::ParserError => e
    raise InvalidVariablesError, "Invalid variables JSON: #{e.message}"
  end

  def handle_error_in_development(e)
    logger.error e.message
    logger.error e.backtrace.join("\n")

    error_json = { errors: [ { message: e.message, backtrace: e.backtrace } ], data: {} }
    if response.committed?
      # A streaming response (eg, with `@defer`) already started, so `render` would fail
      response.stream.write(error_json.to_json)
    else
      render json: error_json, status: 500
    end
  end
end
