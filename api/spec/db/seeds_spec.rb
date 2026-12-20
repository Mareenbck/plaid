require "rails_helper"

RSpec.describe "db/seeds.rb" do
  def run_seeds_in(env)
    allow(Rails).to receive(:env).and_return(ActiveSupport::EnvironmentInquirer.new(env))
    Rails.application.load_seed
  end

  context "in development" do
    it "loads the demo catalogue, films and series" do
      expect { run_seeds_in("development") }.to output(/Demo catalogue: 24 titles/).to_stdout

      expect(Title.movie.count).to eq(12)
      expect(Title.series.count).to eq(12)
    end

    it "can be run again without creating duplicates" do
      expect {
        run_seeds_in("development")
        run_seeds_in("development")
      }.to output.to_stdout

      expect(Title.count).to eq(24)
    end
  end

  %w[production test].each do |env|
    context "in #{env}" do
      it "loads nothing" do
        expect { run_seeds_in(env) }.not_to output.to_stdout

        expect(Title.count).to eq(0)
      end
    end
  end
end
