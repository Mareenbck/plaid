require "rails_helper"

RSpec.describe Tmdb::AvailabilitySync do
  let(:logger) { instance_double(ActiveSupport::Logger, warn: nil) }
  let(:sync) { described_class.new(logger: logger) }
  let(:title) { create_title(title: "Friends") }
  let(:day1) { Date.new(2026, 12, 21) }
  let(:day2) { Date.new(2026, 12, 22) }
  let(:day3) { Date.new(2026, 12, 23) }

  def sync_on(day, **providers)
    sync.call(title, { "watch/providers" => watch_providers(**providers) }, synced_on: day)
  end

  def periods
    title.availabilities.includes(:platform).order(:available_from, :id)
      .map { |a| [ a.platform.name, a.offer_type, a.available_from, a.available_until ] }
  end

  describe "first sync" do
    it "opens an availability per platform and offer, from the sync day" do
      sync_on(day1, flatrate: [ [ 8, "Netflix" ] ], ads: [ [ 1754, "TF1+" ] ])

      expect(periods).to contain_exactly([ "Netflix", "flatrate", day1, nil ], [ "TF1+", "ads", day1, nil ])
      expect(title.availabilities.pluck(:region).uniq).to eq([ "FR" ])
    end

    it "records rent and buy offers too, apart from the included ones" do
      sync_on(day1, rent: [ [ 2, "Apple TV Store" ] ], buy: [ [ 2, "Apple TV Store" ] ])

      expect(periods).to contain_exactly([ "Apple TV Store", "rent", day1, nil ], [ "Apple TV Store", "buy", day1, nil ])
    end

    it "keeps one availability per offer when a platform has several" do
      sync_on(day1, flatrate: [ [ 1754, "TF1+" ] ], ads: [ [ 1754, "TF1+" ] ])

      expect(title.availabilities.pluck(:offer_type)).to contain_exactly("flatrate", "ads")
      expect(Platform.count).to eq(1)
    end

    it "creates the platforms with TMDB's name, logo and display priority, and a slug from the name" do
      sync_on(day1, flatrate: [ [ 381, "Canal+" ] ])

      expect(Platform.sole).to have_attributes(tmdb_provider_id: 381, name: "Canal+", slug: "canal-plus",
        logo_path: "/logo-381.jpg", display_priority: 0, main_platform_id: nil)
    end

    it "gives a unique slug to a platform whose name gives the slug of another one" do
      sync_on(day1, flatrate: [ [ 381, "Canal+" ], [ 9999, "Canal Plus" ] ])

      expect(Platform.order(:tmdb_provider_id).pluck(:slug)).to eq(%w[canal-plus canal-plus-9999])
    end

    it "cleans the stray spaces TMDB leaves in some names" do
      sync_on(day1, flatrate: [ [ 2744, "INA  madelen" ], [ 685, "Cine+ OCS Amazon Channel " ] ])

      expect(Platform.pluck(:name)).to contain_exactly("INA madelen", "Cine+ OCS Amazon Channel")
    end

    it "ignores the other regions and TMDB's link to its page" do
      details = { "watch/providers" => watch_providers(flatrate: [ [ 8, "Netflix" ] ]) }
      details["watch/providers"]["results"]["US"] = { "flatrate" => [ { "provider_id" => 15, "provider_name" => "Hulu" } ] }

      sync.call(title, details, synced_on: day1)

      expect(Platform.pluck(:name)).to eq([ "Netflix" ])
    end

    it "records nothing for a title without offers in France" do
      sync.call(title, { "watch/providers" => { "results" => {} } }, synced_on: day1)

      expect(Availability.count).to eq(0)
    end
  end

  describe "next syncs" do
    it "keeps an availability open while the title stays on the platform" do
      sync_on(day1, flatrate: [ [ 8, "Netflix" ] ])
      sync_on(day2, flatrate: [ [ 8, "Netflix" ] ])

      expect(periods).to eq([ [ "Netflix", "flatrate", day1, nil ] ])
    end

    it "closes the availability on the sync day when the title leaves a platform" do
      sync_on(day1, flatrate: [ [ 8, "Netflix" ], [ 337, "Disney Plus" ] ])
      sync_on(day2, flatrate: [ [ 337, "Disney Plus" ] ])

      expect(periods).to contain_exactly([ "Netflix", "flatrate", day1, day2 ], [ "Disney Plus", "flatrate", day1, nil ])
    end

    it "closes every availability when the title has no offer left in France" do
      sync_on(day1, flatrate: [ [ 8, "Netflix" ] ])
      sync.call(title, { "watch/providers" => { "results" => {} } }, synced_on: day2)

      expect(periods).to eq([ [ "Netflix", "flatrate", day1, day2 ] ])
    end

    it "opens a new availability when the title comes back, keeping the previous period" do
      sync_on(day1, flatrate: [ [ 8, "Netflix" ] ])
      sync_on(day2)
      sync_on(day3, flatrate: [ [ 8, "Netflix" ] ])

      expect(periods).to eq([ [ "Netflix", "flatrate", day1, day2 ], [ "Netflix", "flatrate", day3, nil ] ])
    end

    it "treats a change of offer on the same platform as the end of one offer and the start of another" do
      sync_on(day1, flatrate: [ [ 1754, "TF1+" ] ])
      sync_on(day2, ads: [ [ 1754, "TF1+" ] ])

      expect(periods).to eq([ [ "TF1+", "flatrate", day1, day2 ], [ "TF1+", "ads", day2, nil ] ])
    end

    it "changes nothing when the same sync runs twice on the same day" do
      sync_on(day1, flatrate: [ [ 8, "Netflix" ] ])

      expect { sync_on(day1, flatrate: [ [ 8, "Netflix" ] ]) }.not_to change { periods }
    end

    it "does not touch the availabilities of other titles" do
      other = create_title(title: "Dune")
      make_available(other, create_platform(8, "Netflix"), from: day1)

      sync_on(day2)

      expect(other.availabilities.sole.available_until).to be_nil
    end

    it "refreshes the name, logo and priority of a known platform" do
      sync_on(day1, flatrate: [ [ 8, "Netflix" ] ])
      details = { "watch/providers" => { "results" => { "FR" => { "flatrate" => [
        { "provider_id" => 8, "provider_name" => "Netflix France", "logo_path" => "/new.jpg", "display_priority" => 3 }
      ] } } } }

      sync.call(title, details, synced_on: day2)

      expect(Platform.sole).to have_attributes(name: "Netflix France", logo_path: "/new.jpg", display_priority: 3)
    end

    it "keeps the slug of a renamed platform, so that its URLs still work" do
      sync_on(day1, flatrate: [ [ 8, "Netflix" ] ])
      sync_on(day2, flatrate: [ [ 8, "Netflix France" ] ])

      expect(Platform.sole).to have_attributes(name: "Netflix France", slug: "netflix")
    end
  end

  describe "incomplete response" do
    before { sync_on(day1, flatrate: [ [ 8, "Netflix" ] ]) }

    it "changes nothing when TMDB did not send the watch/providers part" do
      sync.call(title, { "id" => title.tmdb_id }, synced_on: day2)

      expect(periods).to eq([ [ "Netflix", "flatrate", day1, nil ] ])
    end

    it "logs it" do
      sync.call(title, { "id" => title.tmdb_id }, synced_on: day2)

      expect(logger).to have_received(:warn).with(/movie #{title.tmdb_id}: no watch\/providers in the response/)
    end

    it "still treats an answer without France as a departure" do
      sync.call(title, { "watch/providers" => { "results" => { "US" => { "flatrate" => [] } } } }, synced_on: day2)

      expect(periods).to eq([ [ "Netflix", "flatrate", day1, day2 ] ])
    end
  end

  describe "#close_all" do
    it "closes every open availability of the title on the given day, and only those" do
      sync_on(day1, flatrate: [ [ 8, "Netflix" ] ], rent: [ [ 2, "Apple TV Store" ] ])
      other = create_title
      make_available(other, Platform.find_by(tmdb_provider_id: 8), from: day1)

      sync.close_all(title, synced_on: day2)

      expect(periods).to contain_exactly([ "Netflix", "flatrate", day1, day2 ], [ "Apple TV Store", "rent", day1, day2 ])
      expect(other.availabilities.sole.available_until).to be_nil
    end

    it "keeps the dates of the periods already closed" do
      sync_on(day1, flatrate: [ [ 8, "Netflix" ] ])
      sync_on(day2)

      sync.close_all(title, synced_on: day3)

      expect(periods).to eq([ [ "Netflix", "flatrate", day1, day2 ] ])
    end
  end

  describe "variants of a platform" do
    it "ties a known variant to its main platform" do
      sync_on(day1, flatrate: [ [ 8, "Netflix" ], [ 1796, "Netflix Standard with Ads" ] ])

      expect(Platform.find_by(tmdb_provider_id: 1796).main_platform).to eq(Platform.find_by(tmdb_provider_id: 8))
      expect(Platform.find_by(tmdb_provider_id: 8).main_platform).to be_nil
    end

    it "keeps the availability of the real variant" do
      sync_on(day1, flatrate: [ [ 1825, "HBO Max Amazon Channel" ] ])

      expect(periods).to eq([ [ "HBO Max Amazon Channel", "flatrate", day1, nil ] ])
    end

    it "creates the main platform from the list when only a variant has been seen, and completes it later" do
      sync_on(day1, flatrate: [ [ 1825, "HBO Max Amazon Channel" ] ])

      hbo = Platform.find_by(tmdb_provider_id: 1899)
      expect(hbo).to have_attributes(name: "HBO Max", slug: "hbo-max", logo_path: nil, main_platform_id: nil)
      expect(Platform.find_by(tmdb_provider_id: 1825).main_platform).to eq(hbo)

      sync_on(day2, flatrate: [ [ 1899, "HBO Max" ] ])

      expect(hbo.reload.logo_path).to eq("/logo-1899.jpg")
    end

    it "keeps the title on the main platform when it moves from one variant to another" do
      sync_on(day1, flatrate: [ [ 8, "Netflix" ] ])
      sync_on(day2, flatrate: [ [ 1796, "Netflix Standard with Ads" ] ])

      offers = title.reload.platform_offers
      expect(offers.map { |offer| offer.platform.name }).to eq([ "Netflix" ])
      expect(offers.sole.available_from).to eq(day2)
    end
  end

  describe "unknown platforms" do
    it "keeps a platform missing from the list as a main one and logs it" do
      sync_on(day1, flatrate: [ [ 9999, "Nouvelle Plateforme" ] ])

      expect(Platform.sole).to have_attributes(name: "Nouvelle Plateforme", main_platform_id: nil)
      expect(logger).to have_received(:warn).with(/unknown platform 9999 "Nouvelle Plateforme".*Tmdb::PlatformVariants/)
    end

    it "logs it once per sync, not once per title" do
      sync_on(day1, flatrate: [ [ 9999, "Nouvelle Plateforme" ] ])
      sync.call(create_title, { "watch/providers" => watch_providers(flatrate: [ [ 9999, "Nouvelle Plateforme" ] ]) }, synced_on: day1)

      expect(logger).to have_received(:warn).once
    end

    it "does not log the known platforms" do
      sync_on(day1, flatrate: [ [ 8, "Netflix" ], [ 1796, "Netflix Standard with Ads" ] ])

      expect(logger).not_to have_received(:warn)
    end
  end
end
