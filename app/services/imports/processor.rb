# frozen_string_literal: true

module Imports
  class Processor
    BATCH_SIZE = 1000
    include Helpers::Monitoring

    def initialize(import_id)
      @import_id = import_id
      @import = Import.find(import_id)
      @repo = Repository.new(import_id)

      @affiliates_batch = []
      @rows_batch = []
      @current_batch_stats = { success: 0, failed: 0 }
      @campaign_cache = {}
    end

    def call
      log_info("Starting processing. Memory: #{memory_usage}MB")

      return if import.finished?
      return unless import.transition_to("processing")

      run_import_flow
    end

    private

    attr_reader :import, :import_id, :repo, :affiliates_batch, :rows_batch, :current_batch_stats, :campaign_cache

    def run_import_flow
      import.file.open do |file|
        SchemaValidator.validate!(file.path)
        process_file(file.path)
        import.transition_to("completed")
      rescue StandardError => e
        log_error(e)
        handle_failure(e)
      ensure
        Broadcaster.all(import)
        log_info("Finished. Final Memory: #{memory_usage}MB")
      end
    end

    def process_file(file_path)
      CSV.foreach(file_path, headers: true).each_slice(BATCH_SIZE).with_index do |batch, index|
        prewarm_campaign_cache(batch)

        batch.each_with_index do |row, row_index|
          global_row_number = (index * BATCH_SIZE) + row_index + 1
          process_row(row, global_row_number)
        end

        log_info("Processed batch #{index + 1}. Row: #{(index + 1) * BATCH_SIZE}")
        flush_batches
      end
    end

    def process_row(row, row_number)
      campaign_id = find_campaign_id(row["campaign_slug"])
      validator = RowData.new(row: row, campaign_id: campaign_id)

      if validator.valid?
        affiliates_batch << RowTransformer.call(row).merge(campaign_id: campaign_id)
        add_to_row_log(row, row_number, "success")
      else
        add_to_row_log(row, row_number, "failed", validator.errors.join(", "))
      end
    rescue StandardError => e
      add_to_row_log(row, row_number, "failed", "System error: #{e.message}")
      log_error(e, context: "Row ##{row_number}")
    end

    def add_to_row_log(row, row_number, status, error = nil)
      status == "success" ? current_batch_stats[:success] += 1 : current_batch_stats[:failed] += 1

      now = Time.current
      rows_batch << {
        import_id: import_id,
        row_number: row_number,
        status: status,
        error_message: error,
        data: row.to_h.slice("campaign_slug", "email", "first_name", "last_name"),
        created_at: now,
        updated_at: now
      }
    end

    def flush_batches
      return if rows_batch.empty?

      repo.persist_batch(affiliates_batch, rows_batch, current_batch_stats)

      import.reload
      Broadcaster.stats(import)

      affiliates_batch.clear
      rows_batch.clear

      current_batch_stats[:success] = 0
      current_batch_stats[:failed] = 0
    end

    def prewarm_campaign_cache(batch)
      slugs = batch.filter_map { |r| r["campaign_slug"] }.uniq
      new_slugs = slugs.reject { |s| campaign_cache.key?(s) }

      return if new_slugs.empty?

      Campaign.where(slug: new_slugs).pluck(:slug, :id).each { |s, id| campaign_cache[s] = id }
      new_slugs.each { |s| campaign_cache[s] ||= nil }
    end

    def find_campaign_id(slug)
      campaign_cache[slug] if slug.present?
    end

    def handle_failure(exception)
      import.update(status: "failed", error_message: exception.message)
      raise exception
    end
  end
end
