# frozen_string_literal: true

require "rails_helper"

RSpec.describe Imports::Repository do
  let(:import) { create(:import, success_rows_count: 0, failed_rows_count: 0, total_rows_count: 0) }
  let(:campaign) { create(:campaign) }
  let(:repository) { described_class.new(import.id) }

  describe "#persist_batch" do
    let(:affiliates) do
      [
        { campaign_id: campaign.id, email: "new@test.com", first_name: "New" },
        { campaign_id: campaign.id, email: "duplicate@test.com", first_name: "First" },
        { campaign_id: campaign.id, email: "duplicate@test.com", first_name: "Second" }
      ]
    end

    let(:rows) do
      [
        { import_id: import.id, row_number: 1, status: "success", data: {}, created_at: Time.current, updated_at: Time.current },
        { import_id: import.id, row_number: 2, status: "failed", data: {}, created_at: Time.current, updated_at: Time.current }
      ]
    end

    let(:stats) { { success: 1, failed: 1 } }

    it "persists all data atomicity and increments counters" do
      expect do
        repository.persist_batch(affiliates, rows, stats)
      end.to change(Affiliate, :count).by(2)
                                      .and change(ImportRow, :count).by(2)

      import.reload
      expect(import.success_rows_count).to eq(1)
      expect(import.failed_rows_count).to eq(1)
      expect(import.total_rows_count).to eq(2)
    end

    it "performs upsert on existing affiliates" do
      existing = create(:affiliate, campaign: campaign, email: "new@test.com", first_name: "Old")

      repository.persist_batch(affiliates, rows, stats)

      expect(existing.reload.first_name).to eq("New")
    end

    context "when database error occurs" do
      it "raises ActiveRecord::StatementInvalid and rolls back everything" do
        allow(ImportRow).to receive(:insert_all).and_raise(ActiveRecord::StatementInvalid, "DB Error")

        expect do
          repository.persist_batch(affiliates, rows, stats)
        end.to raise_error(ActiveRecord::StatementInvalid)

        import.reload
        expect(import.success_rows_count).to eq(0)
        expect(Affiliate.where(email: "new@test.com")).not_to exist
      end
    end
  end

  describe "#increment_counters" do
    it "is cumulative across multiple calls" do
      repository.persist_batch([], [], { success: 2, failed: 1 })
      repository.persist_batch([], [], { success: 1, failed: 1 })

      import.reload
      expect(import.success_rows_count).to eq(3)
      expect(import.failed_rows_count).to eq(2)
      expect(import.total_rows_count).to eq(5)
    end
  end
end
