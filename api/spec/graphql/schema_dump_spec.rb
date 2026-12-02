require "rails_helper"

RSpec.describe PlaidSchema do
  it "matches the committed schema.graphql used by the front-end codegen" do
    committed = Rails.root.join("schema.graphql").read

    expect(described_class.to_definition).to eq(committed),
      "schema.graphql is outdated: run `bin/rails graphql:schema:idl` (or `cd web && npm run codegen`)"
  end
end
