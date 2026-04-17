# frozen_string_literal: true

require "rails_helper"

RSpec.describe Import, type: :model do
  describe "associations" do
    it { should have_many(:import_rows).dependent(:destroy) }
    it { should have_one_attached(:file) }
  end

  describe "File validations" do
    context "when status is pending" do
      it "is valid with a proper CSV file" do
        import = Import.new(status: "pending")
        import.file.attach(mock_file(content: "email,name\ntest@test.com,John"))

        expect(import).to be_valid
      end

      it "is invalid if the file is too large" do
        import = Import.new(status: "pending")

        large_blob = mock_file(size: 11.megabytes)
        import.file.attach(large_blob)

        expect(import).not_to be_valid
        expect(import.errors[:file]).to include("is too big (max 10 MB)")
      end

      it "is invalid if the content type is not CSV" do
        import = Import.new(status: "pending")
        pdf_blob = mock_file(filename: "document.pdf", content_type: "application/pdf")
        import.file.attach(pdf_blob)

        expect(import).not_to be_valid
        expect(import.errors[:file]).to include("must be a CSV file")
      end
    end

    context "when status is completed" do
      it "does not require a file" do
        import = Import.new(status: "completed", file: nil)
        expect(import).to be_valid
      end
    end
  end

  describe "#transition_to" do
    let(:import) { create(:import, status: "pending") }

    context "when transition is valid" do
      it "updates status from pending to processing" do
        expect(import.transition_to("processing")).to be true
        expect(import.reload.status).to eq("processing")
      end

      it "updates status from processing to completed" do
        import.update!(status: "processing")
        expect(import.transition_to("completed")).to be true
        expect(import.reload.status).to eq("completed")
      end
    end

    context "when transition is invalid" do
      it "does not update status from pending directly to completed" do
        expect(import.transition_to("completed")).to be false
        expect(import.reload.status).to eq("pending")
      end

      it "does not update status if it is already in that state" do
        import.update!(status: "processing")
        expect(import.transition_to("processing")).to be true
      end
    end

    context "concurrency (atomic check)" do
      it "still returns true if another process set it to processing (idempotent)" do
        Import.where(id: import.id).update_all(status: "processing")

        expect(import.transition_to("processing")).to be true
      end
    end
  end

  describe "#finished?" do
    it "returns true for completed" do
      expect(Import.new(status: "completed").finished?).to be true
    end

    it "returns true for failed" do
      expect(Import.new(status: "failed").finished?).to be true
    end

    it "returns false for processing or pending" do
      expect(Import.new(status: "pending").finished?).to be false
      expect(Import.new(status: "processing").finished?).to be false
    end
  end

  describe "time tracking and duration" do
    let(:now) { Time.current }

    it "sets processed_at when transitioning to completed" do
      import = create(:import, status: "processing")

      travel_to now do
        import.transition_to("completed")
        expect(import.reload.processed_at).to be_within(1.second).of(now)
      end
    end

    it "sets processed_at when transitioning to failed" do
      import = create(:import, status: "processing")

      travel_to now do
        import.transition_to("failed")
        expect(import.reload.processed_at).to be_within(1.second).of(now)
      end
    end

    describe "#duration_humanized" do
      it "returns 0 seconds when created_at is nil" do
        expect(Import.new.duration_humanized).to eq("0 seconds")
      end

      it "calculates humanized duration correctly for minutes and seconds" do
        import = build(:import, created_at: now - 65.seconds, processed_at: now)
        expect(import.duration_humanized).to eq("1 minutes 5 seconds")
      end

      it "calculates humanized duration correctly for seconds only" do
        import = build(:import, created_at: now - 10.seconds, processed_at: now)
        expect(import.duration_humanized).to eq("10 seconds")
      end
    end
  end

  describe "additional transitions" do
    let(:import) { create(:import, status: "processing") }

    it "allows transition from processing to failed" do
      expect(import.transition_to("failed")).to be true
      expect(import.reload.status).to eq("failed")
    end

    it "allows retrying (transition from failed back to processing)" do
      import.update!(status: "failed")
      expect(import.transition_to("processing")).to be true
      expect(import.reload.status).to eq("processing")
    end

    it "strictly forbids transition from completed to anything" do
      import.update!(status: "completed")
      expect(import.transition_to("processing")).to be false
      expect(import.reload.status).to eq("completed")
    end
  end

  def mock_file(filename: "test.csv", content: "data", content_type: "text/csv", size: nil)
    blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new(content),
      filename: filename,
      content_type: content_type
    )
    allow(blob).to receive(:byte_size).and_return(size) if size
    blob
  end
end
