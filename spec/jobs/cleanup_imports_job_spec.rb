# frozen_string_literal: true

require "rails_helper"

RSpec.describe CleanupImportsJob, type: :job do
  let!(:very_old_import) { create(:import, created_at: 32.days.ago) }
  let!(:recent_import) { create(:import, created_at: 5.days.ago) }

  describe "#perform" do
    it "removes imports older than 30 days" do
      expect do
        subject.perform
      end.to change(Import, :count).by(-1)

      expect(Import.exists?(very_old_import.id)).to be_falsey
    end

    it "keeps recent imports" do
      subject.perform
      expect(Import.exists?(recent_import.id)).to be_truthy
    end

    it "cleans up associated import rows" do
      create(:import_row, import: very_old_import)

      expect do
        subject.perform
      end.to change(ImportRow, :count).by(-1)
    end

    it "logs the results" do
      expect(Rails.logger).to receive(:info).with(/Deleted 1 old imports/)
      subject.perform
    end
  end
end
