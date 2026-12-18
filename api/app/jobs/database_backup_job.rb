# Daily database backup, scheduled in config/recurring.yml (production only).
# A failure raises, so it shows up as a failed job in Solid Queue.
class DatabaseBackupJob < ApplicationJob
  queue_as :default

  def perform
    DatabaseBackup.call
  end
end
