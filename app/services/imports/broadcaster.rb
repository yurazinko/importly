# frozen_string_literal: true

module Imports
  class Broadcaster
    class << self
      def stats(import)
        return unless import&.id

        safely_broadcast do
          Turbo::StreamsChannel.broadcast_replace_to(
            "import_#{import.id}",
            target: "import_stats_#{import.id}",
            partial: "imports/stats",
            locals: { import: import }
          )
        end
      end

      def all(import)
        return unless import&.id

        safely_broadcast do
          Turbo::StreamsChannel.broadcast_replace_to(
            "import_#{import.id}",
            target: "import_content",
            partial: "imports/results",
            locals: { import_rows: import.import_rows.order(row_number: :asc).page(1).per(50),
                      import: import.reload }
          )

          stats(import)
        end
      end

      private

      def safely_broadcast
        yield
      rescue StandardError => e
        Rails.logger.error "[Broadcaster] Failed to emit UI update: #{e.message}"
      end
    end
  end
end
