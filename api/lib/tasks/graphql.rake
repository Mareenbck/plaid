require "graphql/rake_task"

# Provides `bin/rails graphql:schema:idl`, which dumps schema.graphql for the front-end codegen.
GraphQL::RakeTask.new(schema_name: "PlaidSchema", directory: ".", idl_outfile: "schema.graphql")
