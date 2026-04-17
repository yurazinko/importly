# frozen_string_literal: true

require "rails_helper"
require "sidekiq/testing"

RSpec.describe "Imports", type: :request do
  before { Sidekiq::Testing.inline! }

  describe "GET /imports" do
    it "returns a successful response and assigns imports" do
      create_list(:import, 3)
      get imports_path

      expect(response).to have_http_status(:ok)
      expect(controller.instance_variable_get(:@imports)).to respond_to(:current_page)
    end
  end

  describe "POST /imports" do
    let!(:campaign) { create(:campaign, slug: "summer-sale") }

    context "with valid CSV data" do
      it "creates new affiliates and updates existing ones" do
        existing_affiliate = create(:affiliate,
                                    campaign: campaign,
                                    email: "john.doe@example.com",
                                    first_name: "OldName")

        csv_content = <<~CSV
          campaign_slug,first_name,last_name,email,website_url,commissions_total
          summer-sale,John,Updated,john.doe@example.com,https://new.com,500.0
          summer-sale,Jane,Smith,jane.smith@example.com,,250.00
        CSV

        expect do
          post imports_path, params: { import: { file: fixture_uploaded_file(csv_content) } }
        end.to change(Import, :count).by(1)
                                     .and change(Affiliate, :count).by(1)
                                                                   .and change(ImportRow, :count).by(2)

        existing_affiliate.reload
        expect(existing_affiliate.last_name).to eq("Updated")
        expect(existing_affiliate.commissions_total).to eq(500.0)
      end
    end

    context "performance and counters" do
      it "correctly updates counter cache columns after processing" do
        csv_content = <<~CSV
          campaign_slug,first_name,last_name,email,website_url,commissions_total
          summer-sale,Success,One,s1@example.com,,10
          invalid-slug,Fail,Two,f2@example.com,,20
        CSV

        create(:campaign, slug: "winter-sale")

        post imports_path, params: { import: { file: fixture_uploaded_file(csv_content) } }

        import = Import.last
        import.reload

        expect(import.total_rows_count).to eq(2)
        expect(import.success_rows_count).to eq(1)
        expect(import.failed_rows_count).to eq(1)
        expect(import.status).to eq("completed")
      end
    end

    context "with invalid CSV data" do
      it "creates import with failed rows when data has errors" do
        csv_content = <<~CSV
          campaign_slug,first_name,last_name,email,website_url,commissions_total
          invalid-campaign,John,Doe,john.doe@example.com,https://example.com,100.50
          summer-sale,Jane,Smith,invalid-email,https://example.com,250.00
        CSV

        expect do
          post imports_path, params: { import: { file: fixture_uploaded_file(csv_content) } }
        end.to change(Import, :count).by(1)
                                     .and change(Affiliate, :count).by(0)
                                                                   .and change(ImportRow, :count).by(2)

        import = Import.last
        import.reload

        expect(import.status).to eq("completed")
        expect(import.import_rows.where(status: "failed").count).to eq(2)

        failed_rows = import.import_rows.where(status: "failed").order(:row_number)
        expect(failed_rows.first.error_message).to include("Campaign not found")
        expect(failed_rows.last.error_message).to include("Email")

        expect(response).to redirect_to(import_path(import))
      end
    end

    context "edge cases" do
      it "returns an error message when no file is selected" do
        post imports_path, params: { import: { file: nil } }
        expect(flash[:alert]).to be_present
        expect(flash[:alert].downcase).to include("select", "csv")
      end

      it "handles empty CSV files gracefully" do
        csv_content = "campaign_slug,first_name,last_name,email,website_url,commissions_total\n"

        expect do
          post imports_path, params: { import: { file: fixture_uploaded_file(csv_content) } }
        end.to change(Import, :count).by(1)

        import = Import.last
        import.reload
        expect(import.status).to eq("completed")
        expect(import.total_rows_count).to eq(0)
      end

      context "File upload constraints" do
        it "redirects with alert when file format is invalid (e.g. .txt)" do
          file = Tempfile.new(["test", ".txt"])
          file.write("not a csv")
          file.rewind
          uploaded_file = Rack::Test::UploadedFile.new(file.path, "text/plain")

          post imports_path, params: { import: { file: uploaded_file } }

          expect(response).to redirect_to(new_import_path)
          expect(flash[:alert]).to include("File must be a CSV file")
        end

        it "handles file size validation via Import model" do
          allow_any_instance_of(ActiveStorage::Blob).to receive(:byte_size).and_return(11.megabytes)

          csv_content = "campaign_slug,first_name,last_name,email,website_url,commissions_total\n"
          post imports_path, params: { import: { file: fixture_uploaded_file(csv_content) } }

          expect(response).to redirect_to(new_import_path)
          expect(flash[:alert]).to include("is too big")
        end
      end

      context "Schema and System failures" do
        it "marks import as failed when headers are missing" do
          csv_content = "wrong_header,another_one\nvalue1,value2"

          post imports_path, params: { import: { file: fixture_uploaded_file(csv_content) } }

          import = Import.last
          expect(import.status).to eq("failed")
          expect(import.error_message).to include("Missing required headers")
          expect(response).to redirect_to(new_import_path)
        end

        it "completes import even if some rows are system-level failures" do
          allow(Imports::RowData).to receive(:new).and_raise(StandardError.new("Unexpected crash"))

          csv_content = "campaign_slug,first_name,last_name,email,website_url,commissions_total\nsummer-sale,John,Doe,j@e.com,,10"

          post imports_path, params: { import: { file: fixture_uploaded_file(csv_content) } }

          import = Import.last
          expect(import.status).to eq("completed")
          expect(import.failed_rows_count).to eq(1)
          expect(import.import_rows.first.error_message).to include("System error: Unexpected crash")
        end
      end

      context "Concurrent processing protection" do
        it "does not re-process an import that is already completed" do
          import = create(:import, status: "completed")

          processor = Imports::Processor.new(import.id)
          result = processor.call

          expect(result).to be_nil
          expect(import.reload.status).to eq("completed")
        end
      end

      context "Data normalization" do
        it "ensures emails are normalized during the request-to-db flow" do
          csv_content = "campaign_slug,first_name,last_name,email,website_url,commissions_total\nsummer-sale,John,Doe,\"  MIXED_case@Example.com  \",,100"

          post imports_path, params: { import: { file: fixture_uploaded_file(csv_content) } }

          normalized_email = "mixed_case@example.com"
          expect(Affiliate.exists?(["LOWER(email) = ?", normalized_email])).to be_truthy

          last_affiliate = Affiliate.order(:created_at).last
          expect(last_affiliate.email).to eq(normalized_email)
        end
      end
    end
  end

  describe "GET /imports/:id" do
    let(:import_record) { create(:import) }

    it "paginates the results" do
      create_list(:import_row, 60, import: import_record)

      get import_path(import_record)

      rows = controller.instance_variable_get(:@import_rows)
      expect(rows.size).to eq(50)
    end
  end

  private

  def fixture_uploaded_file(csv_content)
    file = Tempfile.new(["test_import", ".csv"])
    file.write(csv_content)
    file.rewind

    Rack::Test::UploadedFile.new(
      file.path,
      "text/csv",
      original_filename: "test_import.csv"
    )
  end
end
