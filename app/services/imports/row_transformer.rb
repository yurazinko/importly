# frozen_string_literal: true

module Imports
  class RowTransformer
    def self.call(row)
      now = Time.current

      {
        email: row["email"].to_s.downcase.strip,
        first_name: row["first_name"],
        last_name: row["last_name"],
        website_url: row["website_url"].presence,
        commissions_total: (row["commissions_total"].presence || 0).to_d,
        created_at: now,
        updated_at: now
      }
    end
  end
end
