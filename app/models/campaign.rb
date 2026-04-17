# frozen_string_literal: true

class Campaign < ApplicationRecord
  validates :slug,
            presence: true,
            uniqueness: true,
            format: { with: /\A[a-z0-9]+(?:-[a-z0-9]+)*\Z/ }

  has_many :affiliates, dependent: :destroy
end
