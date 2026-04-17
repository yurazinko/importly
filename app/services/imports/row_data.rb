# frozen_string_literal: true

module Imports
  RowData = Struct.new(:row, :campaign_id, keyword_init: true) do
    def valid?
      errors.empty?
    end

    def errors
      @errors ||= begin
        errs = []
        errs << "Campaign not found" if campaign_id.nil?
        errs << "Email is invalid" unless email_valid?
        errs
      end
    end

    private

    def email_valid?
      row["email"].present? && row["email"].strip.match?(URI::MailTo::EMAIL_REGEXP)
    end
  end
end
