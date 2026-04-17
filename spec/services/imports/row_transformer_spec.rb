# frozen_string_literal: true

require "rails_helper"

RSpec.describe Imports::RowTransformer do
  describe ".call" do
    let(:row) do
      {
        "email" => "  User@Example.COM  ",
        "first_name" => "John",
        "last_name" => "Doe",
        "website_url" => "",
        "commissions_total" => "150.50"
      }
    end

    subject { described_class.call(row) }

    it "normalizes email (lowercase and stripped)" do
      expect(subject[:email]).to eq("user@example.com")
    end

    it "converts commissions_total to float" do
      expect(subject[:commissions_total]).to eq(150.5)
    end

    it "handles empty website_url as nil" do
      expect(subject[:website_url]).to be_nil
    end

    it "adds timestamps" do
      expect(subject[:created_at]).to be_a(Time)
      expect(subject[:updated_at]).to be_a(Time)
    end

    it "returns the expected keys for database insertion" do
      expected_keys = %i[email first_name last_name website_url commissions_total created_at updated_at]
      expect(subject.keys).to match_array(expected_keys)
    end
  end
end
