# Requests made to a rate-limited API on one day (Paris time). The quota is reserved before each call, so that it can
# never be exceeded, even by two processes at once or by a job run several times the same day.
class ApiUsage < ApplicationRecord
  validates :provider, :day, presence: true

  # Counts one more request of `provider` today if the count stays within `limit`, in a single atomic statement.
  # Returns false, without counting, once the limit is reached.
  def self.reserve(provider, limit:, day: Date.current)
    return false unless limit.positive?

    sql = sanitize_sql([ <<~SQL.squish, { provider: provider, day: day, now: Time.current, limit: limit } ])
      INSERT INTO api_usages (provider, day, requests_count, created_at, updated_at)
      VALUES (:provider, :day, 1, :now, :now)
      ON CONFLICT (provider, day) DO UPDATE
        SET requests_count = api_usages.requests_count + 1, updated_at = EXCLUDED.updated_at
        WHERE api_usages.requests_count < :limit
      RETURNING requests_count
    SQL
    connection.select_value(sql).present?
  end

  def self.used(provider, day: Date.current)
    where(provider: provider, day: day).pick(:requests_count) || 0
  end
end
