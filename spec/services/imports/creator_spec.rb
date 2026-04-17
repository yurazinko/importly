# frozen_string_literal: true

require "rails_helper"
require "sidekiq/testing"

RSpec.describe Imports::Creator do
  let(:file_path) { Rails.root.join("spec/fixtures/files/valid.csv") }

  before do
    FileUtils.mkdir_p(File.dirname(file_path))
    File.write(file_path, "campaign_slug,email\nsummer,test@ex.com")
  end

  let(:uploaded_file) do
    fixture_file_upload(file_path, "text/csv")
  end

  describe "#call" do
    context "with valid params" do
      let(:params) { { file: uploaded_file } }
      subject { described_class.new(params) }

      it "creates an Import record and enqueues a job" do
        Sidekiq::Testing.fake! do
          expect do
            result = subject.call
            expect(result).to be true
          end.to change(Import, :count).by(1)
                                       .and change(ImportAffiliatesJob.jobs, :size).by(1)

          import = Import.last
          expect(ImportAffiliatesJob.jobs.last["args"]).to include(import.id)
          expect(import.filename).to eq("valid.csv")
        end
      end
    end

    context "with invalid file type" do
      let(:invalid_file) { fixture_file_upload(file_path, "application/pdf") }
      let(:params) { { file: invalid_file } }
      subject { described_class.new(params) }

      it "does not create import and returns error" do
        expect { subject.call }.not_to change(Import, :count)
        expect(subject.errors).to include("File must be a CSV file")
      end
    end

    context "when file is missing" do
      let(:params) { { file: nil } }
      subject { described_class.new(params) }

      it "returns false and populates errors" do
        expect do
          result = subject.call
          expect(result).to be false
        end.not_to change(Import, :count)

        expect(subject.errors).to include("Please select a CSV file to upload.")
      end
    end

    context "when database error occurs" do
      let(:params) { { file: uploaded_file } }
      subject { described_class.new(params) }

      it "rescues error and returns false" do
        import_double = instance_double(Import)
        allow(Import).to receive(:new).and_return(import_double)
        allow(import_double).to receive(:file).and_return(double(attach: true))

        allow(import_double).to receive(:save).and_raise(StandardError.new("DB Failure"))

        result = subject.call

        expect(result).to be false
        expect(subject.errors.first).to include("DB Failure")
      end
    end

    context "when sidekiq fails to enqueue" do
      let(:params) { { file: uploaded_file } }
      subject { described_class.new(params) }

      it "rescues sidekiq error and returns false" do
        allow(ImportAffiliatesJob).to receive(:perform_async).and_raise(RuntimeError, "Redis connection error")

        expect { subject.call }.to change(Import, :count).by(1)
        expect(subject.errors.first).to include("Redis connection error")
      end
    end
  end
end
