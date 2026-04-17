# frozen_string_literal: true

require "rails_helper"

RSpec.describe Imports::Broadcaster do
  let(:import) { create(:import) }

  describe ".stats" do
    it "broadcasts a replace message to the correct channel and target" do
      expect(Turbo::StreamsChannel).to receive(:broadcast_replace_to).with(
        "import_#{import.id}",
        target: "import_stats_#{import.id}",
        partial: "imports/stats",
        locals: { import: import }
      )

      described_class.stats(import)
    end

    it "swallows errors and logs them" do
      allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to).and_raise(StandardError, "Redis down")
      expect(Rails.logger).to receive(:error).with(/Failed to emit UI update: Redis down/)

      expect { described_class.stats(import) }.not_to raise_error
    end
  end

  describe ".all" do
    it "broadcasts to import_content and then calls stats" do
      expect(Turbo::StreamsChannel).to receive(:broadcast_replace_to).with(
        "import_#{import.id}",
        target: "import_content",
        partial: "imports/results",
        locals: hash_including(:import_rows, :import)
      )

      expect(Turbo::StreamsChannel).to receive(:broadcast_replace_to).with(
        "import_#{import.id}",
        target: "import_stats_#{import.id}",
        partial: "imports/stats",
        locals: { import: import }
      )

      described_class.all(import)
    end

    it "returns early if import id is missing" do
      unpersisted_import = Import.new
      expect(Turbo::StreamsChannel).not_to receive(:broadcast_replace_to)

      described_class.all(unpersisted_import)
    end
  end
end
