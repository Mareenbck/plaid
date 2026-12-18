require "rails_helper"
require "fugit"

RSpec.describe DatabaseBackupJob do
  it "runs a database backup" do
    allow(DatabaseBackup).to receive(:call)

    described_class.perform_now

    expect(DatabaseBackup).to have_received(:call)
  end

  it "is scheduled every day at 3am Paris time in production" do
    recurring = ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/recurring.yml"))
    task = recurring.dig("production", "database_backup")

    expect(task).to include("class" => "DatabaseBackupJob")
    expect(Fugit.parse(task["schedule"]).to_cron_s).to eq("0 3 * * * Europe/Paris")
  end
end
