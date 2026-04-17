# frozen_string_literal: true

module Imports
  class SchemaValidator
    REQUIRED_HEADERS = %w[email campaign_slug first_name last_name].freeze

    def self.validate!(file_path)
      raise StandardError, "The uploaded file is empty" if File.empty?(file_path)

      headers = read_headers(file_path)

      raise StandardError, "CSV file must contain a header row" if headers.blank?

      missing = REQUIRED_HEADERS - headers
      return unless missing.any?

      raise StandardError, "Missing required headers: #{missing.join(', ')}"
    end

    def self.read_headers(file_path)
      headers = File.open(file_path, "r:bom|utf-8") do |f|
        CSV.parse_line(f)
      end

      headers&.map { |h| h.to_s.strip.downcase }
    rescue CSV::MalformedCSVError => e
      raise StandardError, "Invalid CSV format: #{e.message}"
    rescue EOFError
      nil
    end
  end
end
