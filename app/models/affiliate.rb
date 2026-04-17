# frozen_string_literal: true

class Affiliate < ApplicationRecord
  belongs_to :campaign

  validates :first_name, presence: true
  validates :last_name, presence: true
  validates :email, presence: true, uniqueness: { scope: :campaign_id }

  validates :website_url, url: { allow_nil: true }
  validates :email, presence: true, email: { mode: :strict, require_fqdn: true }, uniqueness: { scope: :campaign_id }
  validates :commissions_total, numericality: { greater_than_or_equal_to: 0 }
end
