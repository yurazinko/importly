require "rails_helper"

RSpec.describe ImportAffiliatesJob, type: :job do
  let!(:campaign) { create(:campaign, slug: "test-campaign") }
  let(:import)    { create(:import, status: :pending) }
  let(:job)       { described_class.new }

  # Створюємо реальний тимчасовий файл
  let(:csv_file) do
    file = Tempfile.new(['test_affiliates', '.csv'])
    file.write("campaign_slug,email,first_name\n")
    file.write("test-campaign,test@example.com,New Name\n")
    file.write("test-campaign,user2@test.com,User 2\n")
    file.write("test-campaign,user3@test.com,User 3\n")
    file.rewind
    file
  end

  before do
    import.file.attach(io: File.open(csv_file.path), filename: 'test.csv', content_type: 'text/csv')

    allow(Imports::SchemaValidator).to receive(:validate!).and_return(true)
  end

  after do
    csv_file.unlink
  end

  describe "#perform" do
    context "when a retry occurs (Idempotency check)" do
      it "does not create duplicate affiliates on repeated execution" do
        expect {
          job.perform(import.id)
        }.to change(Affiliate, :count).by(3)

        expect(import.reload.status).to eq("completed")

        import.update!(status: :pending)

        expect {
          job.perform(import.id)
        }.not_to change(Affiliate, :count)

        expect(import.reload.status).to eq("completed")
      end
    end

    context "when data is partially loaded (Partial Success / Upsert check)" do
      it "correctly updates existing records instead of creating duplicates" do
        create(:affiliate, campaign: campaign, email: "test@example.com", first_name: "Old Name")

        job.perform(import.id)

        affiliate = Affiliate.find_by(email: "test@example.com")
        expect(affiliate.first_name).to eq("New Name")
        expect(Affiliate.count).to eq(3)
      end
    end

    context "when processing is interrupted by an error (Crash & Success Retry)" do
      it "maintains data integrity after a successful retry" do
        allow_any_instance_of(Imports::Processor).to receive(:process_file).and_raise("Sudden Server Crash!")

        expect { job.perform(import.id) }.to raise_error("Sudden Server Crash!")
        expect(import.reload.status).to eq("failed")

        allow_any_instance_of(Imports::Processor).to receive(:process_file).and_call_original
        import.update!(status: :pending)

        expect { job.perform(import.id) }.to change(Affiliate, :count).by(3)
        expect(import.reload.status).to eq("completed")
      end
    end

    context "when job is already being processed (Race Condition)" do
      it "exits immediately if status is not 'pending'" do
        import.update!(status: :processing)
        expect(Imports::Processor).not_to receive(:new)
        job.perform(import.id)
      end
    end
  end
end
