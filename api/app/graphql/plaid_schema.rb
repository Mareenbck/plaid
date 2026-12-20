# frozen_string_literal: true

class PlaidSchema < GraphQL::Schema
  query(Types::QueryType)

  # For batch-loading (see https://graphql-ruby.org/dataloader/overview.html)
  use GraphQL::Dataloader

  # Union and Interface Resolution
  def self.resolve_type(abstract_type, obj, ctx)
    # TODO: Implement this method
    # to return the correct GraphQL object type for `obj`
    raise(GraphQL::RequiredImplementationMissingError)
  end

  # Limit the depth and size of incoming queries:
  max_depth(15)

  # Connections (e.g. `titles`) return 20 items by default and never more than 50.
  default_page_size(20)
  default_max_page_size(50)
  max_query_string_tokens(5000)

  # Stop validating when it encounters this many errors:
  validate_max_errors(100)
end
