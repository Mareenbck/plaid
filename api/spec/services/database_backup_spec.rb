require "rails_helper"

RSpec.describe DatabaseBackup do
  let(:now) { Time.utc(2026, 12, 14, 2, 0, 0) }
  let(:bucket) { "plaid-backups" }
  let(:s3) { Aws::S3::Client.new(stub_responses: true) }
  let(:uploads) { {} }
  let(:fake_dumper) { ->(path) { File.write(path, "PGDMP fake dump") } }
  let(:database_name) { ActiveRecord::Base.connection_db_config.database }

  def backup(dumper: fake_dumper)
    described_class.new(s3: s3, bucket: bucket, dumper: dumper, now: now)
  end

  def s3_operations
    s3.api_requests.map { |request| request[:operation_name] }
  end

  def deleted_keys
    s3.api_requests.select { |request| request[:operation_name] == :delete_object }.map { |request| request[:params][:key] }
  end

  def stored_backup(key, age)
    { key: key, last_modified: now - age }
  end

  before do
    s3.stub_responses(:put_object, lambda { |context|
      uploads[context.params[:key]] = context.params[:body].read
      {}
    })
    s3.stub_responses(:list_objects_v2, contents: [])
  end

  describe "#call" do
    it "uploads the dump under a timestamped key named after the database" do
      key = backup.call

      expect(key).to eq("postgres/#{database_name}-20261214T020000Z.dump")
      expect(uploads).to eq(key => "PGDMP fake dump")
    end

    it "uploads to the configured bucket" do
      backup.call

      put_request = s3.api_requests.find { |request| request[:operation_name] == :put_object }
      expect(put_request[:params][:bucket]).to eq(bucket)
    end

    it "only looks at backups under its own prefix when cleaning up" do
      backup.call

      list_request = s3.api_requests.find { |request| request[:operation_name] == :list_objects_v2 }
      expect(list_request[:params]).to include(bucket: bucket, prefix: "postgres/")
    end
  end

  describe "retention" do
    it "deletes backups older than 30 days" do
      s3.stub_responses(:list_objects_v2, contents: [ stored_backup("postgres/old.dump", 31.days) ])

      backup.call

      expect(deleted_keys).to eq([ "postgres/old.dump" ])
    end

    it "keeps backups up to 30 days old" do
      s3.stub_responses(:list_objects_v2, contents: [
        stored_backup("postgres/recent.dump", 1.day),
        stored_backup("postgres/limit.dump", 30.days)
      ])

      backup.call

      expect(deleted_keys).to be_empty
    end

    it "never deletes the backup it just uploaded" do
      key = "postgres/#{database_name}-20261214T020000Z.dump"
      s3.stub_responses(:list_objects_v2, contents: [ stored_backup(key, 365.days) ])

      backup.call

      expect(deleted_keys).to be_empty
    end
  end

  context "when pg_dump fails" do
    let(:failing_dumper) { ->(_path) { raise DatabaseBackup::Error, "pg_dump failed: connection refused" } }

    it "raises the error so the job is marked as failed" do
      expect { backup(dumper: failing_dumper).call }.to raise_error(DatabaseBackup::Error, /connection refused/)
    end

    it "neither uploads nor deletes anything" do
      s3.stub_responses(:list_objects_v2, contents: [ stored_backup("postgres/old.dump", 31.days) ])

      expect { backup(dumper: failing_dumper).call }.to raise_error(DatabaseBackup::Error)
      expect(s3_operations).to be_empty
    end
  end

  context "when the upload fails" do
    it "raises and keeps the existing backups" do
      s3.stub_responses(:put_object, "ServiceUnavailable")
      s3.stub_responses(:list_objects_v2, contents: [ stored_backup("postgres/old.dump", 31.days) ])

      expect { backup.call }.to raise_error(Aws::S3::Errors::ServiceUnavailable)
      expect(deleted_keys).to be_empty
    end
  end

  context "when the backup settings are missing from credentials" do
    it "fails with an explicit error instead of backing up nowhere" do
      allow(Rails.application.credentials).to receive(:backup!).and_raise(KeyError, ":backup is blank")

      expect { described_class.new(dumper: fake_dumper, now: now) }.to raise_error(KeyError, /backup/)
    end
  end
end
