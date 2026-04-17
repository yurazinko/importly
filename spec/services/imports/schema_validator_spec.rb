# frozen_string_literal: true

require "rails_helper"

RSpec.describe Imports::SchemaValidator do
  let(:tmp_file) { Tempfile.new(["test", ".csv"]) }
  let(:path) { tmp_file.path }

  after do
    tmp_file.unlink
  end

  describe ".validate!" do
    it "passes when all required headers are present" do
      CSV.open(path, "wb") do |csv|
        csv << %w[email campaign_slug first_name last_name extra_field]
      end

      expect { described_class.validate!(path) }.not_to raise_error
    end

    it "raises error when the file is empty" do
      expect do
        described_class.validate!(path)
      end.to raise_error(StandardError, "The uploaded file is empty")
    end

    it "raises error when required headers are missing" do
      CSV.open(path, "wb") do |csv|
        csv << %w[email first_name]
      end

      expect do
        described_class.validate!(path)
      end.to raise_error(StandardError, /Missing required headers: campaign_slug, last_name/)
    end

    it "raises error for malformed CSV" do
      File.write(path, "email,campaign_slug,\"malformed column\nvalue1,value2")

      expect do
        described_class.validate!(path)
      end.to raise_error(StandardError, /Invalid CSV format/)
    end

    it "handles BOM and mixed casing in headers" do
      CSV.open(path, "wb") do |csv|
        csv << ["  EMAIL  ", "Campaign_Slug", "first_name", "LAST_NAME"]
      end

      expect { described_class.validate!(path) }.not_to raise_error
    end
  end
end
