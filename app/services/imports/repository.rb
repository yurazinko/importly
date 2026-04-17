# frozen_string_literal: true

module Imports
  class Repository
    def initialize(import_id)
      @import_id = import_id
    end

    def persist_batch(affiliates, rows, stats)
      unique_affiliates = affiliates.index_by { |a| [a[:campaign_id], a[:email]] }.values

      ActiveRecord::Base.transaction do
        insert_affiliates(unique_affiliates) if unique_affiliates.any?
        insert_import_rows(rows) if rows.any?
        increment_counters(stats)
      end
    rescue ActiveRecord::StatementInvalid => e
      Rails.logger.error "[Import ##{import_id}] Database persistence failed: #{e.message}"
      raise e
    end

    private

    attr_reader :import_id

    def insert_affiliates(list)
      Affiliate.upsert_all(
        list,
        unique_by: %i[campaign_id email],
        update_only: %i[first_name last_name website_url commissions_total]
      )
    end

    def insert_import_rows(rows)
      ImportRow.insert_all(rows)
    end

    def increment_counters(stats)
      Import.where(id: import_id).update_all(
        [
          "success_rows_count = success_rows_count + ?,
          failed_rows_count = failed_rows_count + ?,
          total_rows_count = total_rows_count + ?,
          updated_at = ?",
          stats[:success].to_i,
          stats[:failed].to_i,
          (stats[:success].to_i + stats[:failed].to_i),
          Time.current
        ]
      )
    end
  end
end
