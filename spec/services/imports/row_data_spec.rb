# frozen_string_literal: true

require "rails_helper"

RSpec.describe Imports::RowData do
  let(:valid_row) { { "email" => "test@example.com", "campaign_slug" => "summer" } }
  let(:campaign_id) { 123 }

  describe "#valid?" do
    it "returns true when campaign_id is present and email is valid" do
      validator = described_class.new(row: valid_row, campaign_id: campaign_id)
      expect(validator.valid?).to be true
      expect(validator.errors).to be_empty
    end

    it "returns false when campaign_id is nil" do
      validator = described_class.new(row: valid_row, campaign_id: nil)
      expect(validator.valid?).to be false
      expect(validator.errors).to include("Campaign not found")
    end

    context "email validation" do
      it "is invalid if email is missing" do
        row = { "email" => nil }
        validator = described_class.new(row: row, campaign_id: campaign_id)

        expect(validator.valid?).to be false
        expect(validator.errors).to include("Email is invalid")
      end

      it "is invalid if email format is wrong" do
        row = { "email" => "not-an-email" }
        validator = described_class.new(row: row, campaign_id: campaign_id)

        expect(validator.valid?).to be false
        expect(validator.errors).to include("Email is invalid")
      end

      it "is valid if email has extra spaces" do
        row = { "email" => "  clean@test.com  " }
        validator = described_class.new(row: row, campaign_id: campaign_id)

        expect(validator.valid?).to be true
      end
    end
  end

  describe "error accumulation" do
    it "can return multiple errors at once" do
      validator = described_class.new(row: { "email" => "wrong" }, campaign_id: nil)

      expect(validator.errors).to contain_exactly("Campaign not found", "Email is invalid")
    end
  end
end
