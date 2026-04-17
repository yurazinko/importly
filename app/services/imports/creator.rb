# frozen_string_literal: true

module Imports
  class Creator
    attr_reader :import, :errors

    ALLOWED_TYPES = %w[text/csv application/csv].freeze

    def initialize(params)
      @file = params[:file]
      @errors = []
    end

    def call
      return false unless valid_input?

      create_and_enqueue
    rescue StandardError => e
      Rails.logger.error "[Import] Unexpected creation failure: #{e.message}"
      @errors << "Something went wrong during upload: #{e.message}"
      false
    end

    private

    attr_reader :file

    def valid_input?
      if file.blank?
        @errors << "Please select a CSV file to upload."
      elsif ALLOWED_TYPES.exclude?(file.content_type)
        @errors << "File must be a CSV file"
      end

      @errors.empty?
    end

    def create_and_enqueue
      @import = Import.new(
        filename: file.original_filename,
        status: "pending"
      )
      @import.file.attach(file)

      if @import.save
        ImportAffiliatesJob.perform_async(@import.id)
        true
      else
        @errors = @import.errors.full_messages
        false
      end
    end
  end
end
