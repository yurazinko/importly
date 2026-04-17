# frozen_string_literal: true

require "rails_helper"

RSpec.describe Imports::Processor do
  let(:import) { create(:import) }
  let(:campaign) { create(:campaign, slug: "summer-campaign") }
  let(:processor) { described_class.new(import.id) }

  let(:csv_path) do
    path = Rails.root.join("tmp", "test_import_#{Time.current.to_i}.csv")
    CSV.open(path, "wb") do |csv|
      csv << %w[campaign_slug email first_name last_name website_url commissions_total]
      csv << ["summer-campaign", "john@example.com", "John", "Doe", "http://test.com", "10.5"]
      csv << ["invalid-slug", "bad-email", "Jane", "Smith", "", "0"]
    end
    path
  end

  after do
    FileUtils.rm_f(csv_path)
  end

  describe "#call" do
    before do
      import.file.attach(
        io: File.open(csv_path),
        filename: "test_import.csv",
        content_type: "text/csv"
      )
    end

    it "creates affiliates for valid rows and logs import rows" do
      create(:campaign, slug: "summer-campaign")

      expect do
        processor.call
      end.to change(Affiliate, :count).by(1)
                                      .and change(ImportRow, :count).by(2)

      success_row = ImportRow.find_by(status: "success")
      failed_row = ImportRow.find_by(status: "failed")

      expect(success_row.row_number).to eq(1)
      expect(failed_row.row_number).to eq(2)
      expect(failed_row.error_message).to include("Campaign not found")
    end

    it "performs upsert on existing affiliates" do
      existing = create(:affiliate, campaign: campaign, email: "john@example.com", first_name: "OldName")

      processor.call

      expect(existing.reload.first_name).to eq("John")
      expect(Affiliate.count).to eq(1)
    end

    context "batch processing" do
      it "flushes batches every BATCH_SIZE rows" do
        stub_const("Imports::Processor::BATCH_SIZE", 1)

        expect(ActiveRecord::Base).to receive(:transaction).twice.and_call_original

        processor.call
      end
    end

    context "error handling" do
      it "logs a system error if something goes wrong during row processing" do
        allow(Imports::RowData).to receive(:new).and_raise(StandardError.new("Unexpected crash"))

        expect { processor.call }.to change(ImportRow, :count).by(2)

        first_row = ImportRow.order(:row_number).first
        expect(first_row.error_message).to eq("System error: Unexpected crash")
        expect(first_row.status).to eq("failed")
      end

      it "marks import as failed and re-raises when a fatal error occurs" do
        allow(Imports::SchemaValidator).to receive(:validate!).and_raise(StandardError.new("Schema invalid"))

        expect { processor.call }.to raise_error(StandardError, "Schema invalid")
        expect(import.reload.status).to eq("failed")
        expect(import.error_message).to eq("Schema invalid")
      end
    end

    describe "state management" do
      it "transitions import to completed on success" do
        processor.call
        expect(import.reload.status).to eq("completed")
      end

      it "early returns if import is already finished" do
        import.update!(status: "completed")
        expect(processor).not_to receive(:process_file)

        processor.call
      end
    end

    describe "data slimming" do
      it "slices only necessary fields for the data column" do
        processor.call

        json_data = ImportRow.first.data

        expect(json_data.keys).to match_array(%w[campaign_slug email first_name last_name])
        expect(json_data.keys).not_to include("website_url", "commissions_total")
      end
    end
  end
end
