# frozen_string_literal: true

module Imports
  module Helpers
    module Monitoring
      def log_info(message)
        Rails.logger.info "[Import ##{@import_id}] #{message}"
      end

      def log_error(error, context: nil)
        msg = "[Import ##{@import_id}] #{context} FAILED: #{error.message}"
        Rails.logger.error "#{msg}\n#{error.backtrace.first(5).join("\n")}"
      end

      def memory_usage
        status = File.read("/proc/self/status")
        rss_line = status.match(/^VmRSS:\s+(\d+)\s+kB$/)

        return 0 unless rss_line

        (rss_line[1].to_f / 1024).round(2)
      end
    end
  end
end
