require "rails_helper"

RSpec.describe AdminAccess do
  describe ".granted?" do
    it "grants the right password" do
      expect(described_class.granted?("test-admin-password", password: "test-admin-password")).to be(true)
    end

    it "refuses a wrong password, of any length" do
      expect(described_class.granted?("test-admin-passwore", password: "test-admin-password")).to be(false)
      expect(described_class.granted?("test-admin", password: "test-admin-password")).to be(false)
    end

    it "refuses a missing password" do
      expect(described_class.granted?(nil, password: "test-admin-password")).to be(false)
      expect(described_class.granted?("", password: "test-admin-password")).to be(false)
    end

    it "refuses everyone when no password is set in the credentials" do
      expect(described_class.granted?("", password: nil)).to be(false)
      expect(described_class.granted?("anything", password: "")).to be(false)
    end

    it "compares in constant time" do
      allow(ActiveSupport::SecurityUtils).to receive(:secure_compare).and_call_original

      described_class.granted?("guess", password: "test-admin-password")

      expect(ActiveSupport::SecurityUtils).to have_received(:secure_compare).with("guess", "test-admin-password")
    end
  end
end
