require "aws-sdk-s3"
require "open3"

# Dumps the primary database with pg_dump, uploads it to S3-compatible object storage,
# then deletes the backups older than RETENTION.
#
# Storage settings come from Rails credentials (`bin/rails credentials:edit`):
#   backup:
#     endpoint: https://s3.fr-par.scw.cloud
#     region: fr-par
#     bucket: plaid-backups
#     access_key_id: ...
#     secret_access_key: ...
#
# Restore: download a .dump file, then `pg_restore --clean --no-owner -d <database> <file>`.
class DatabaseBackup
  class Error < StandardError; end

  RETENTION = 30.days
  KEY_PREFIX = "postgres/".freeze

  def self.call(...)
    new(...).call
  end

  def initialize(s3: nil, bucket: nil, dumper: nil, now: Time.current)
    @s3 = s3 || default_s3_client
    @bucket = bucket || settings.fetch(:bucket)
    @dumper = dumper || method(:pg_dump)
    @now = now
  end

  # Returns the key of the uploaded backup.
  def call
    key = "#{KEY_PREFIX}#{database_config[:database]}-#{@now.utc.strftime('%Y%m%dT%H%M%SZ')}.dump"

    Tempfile.create([ "plaid-backup", ".dump" ]) do |file|
      @dumper.call(file.path)
      File.open(file.path, "rb") { |body| @s3.put_object(bucket: @bucket, key: key, body: body) }
    end

    delete_expired_backups(except: key)
    key
  end

  private

  def pg_dump(path)
    command = [
      "pg_dump", "--format=custom", "--no-owner",
      "--host", database_config[:host].to_s,
      "--port", database_config[:port].to_s,
      "--username", database_config[:username].to_s,
      "--file", path,
      database_config[:database].to_s
    ]
    _stdout, stderr, status = Open3.capture3({ "PGPASSWORD" => database_config[:password].to_s }, *command)
    raise Error, "pg_dump failed: #{stderr.strip}" unless status.success?
  end

  def delete_expired_backups(except:)
    expiry = @now - RETENTION

    @s3.list_objects_v2(bucket: @bucket, prefix: KEY_PREFIX).each do |page|
      page.contents.each do |object|
        next if object.key == except || object.last_modified >= expiry

        @s3.delete_object(bucket: @bucket, key: object.key)
      end
    end
  end

  def database_config
    @database_config ||= ActiveRecord::Base.connection_db_config.configuration_hash
  end

  def settings
    @settings ||= Rails.application.credentials.backup!
  end

  def default_s3_client
    Aws::S3::Client.new(
      endpoint: settings.fetch(:endpoint),
      region: settings.fetch(:region),
      access_key_id: settings.fetch(:access_key_id),
      secret_access_key: settings.fetch(:secret_access_key),
      # Some S3-compatible providers reject the checksums newer SDKs add by default.
      request_checksum_calculation: "when_required",
      response_checksum_validation: "when_required"
    )
  end
end
