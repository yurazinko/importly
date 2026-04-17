# frozen_string_literal: true

class Import < ApplicationRecord
  has_many :import_rows, dependent: :destroy
  has_one_attached :file

  ACCEPTABLE_CONTENT_TYPES = %w[text/csv application/csv].freeze

  TRANSITION_MAP = {
    "processing" => %w[pending processing failed],
    "completed" => ["processing"],
    "failed" => ["processing"]
  }.freeze

  validate :validate_file_content, if: -> { file.attached? }

  def transition_to(new_status)
    allowed_from = TRANSITION_MAP[new_status]
    return false if allowed_from.blank?

    now = Time.current

    updates = { status: new_status, updated_at: now }
    updates[:processed_at] = now if finished?(new_status)

    Import.where(id: id, status: allowed_from).update_all(updates).positive?
  end

  def finished?(status_to_check = nil)
    %w[completed failed].include?(status_to_check.presence || status)
  end

  def self.acceptable_content_type?(content_type)
    ACCEPTABLE_CONTENT_TYPES.include?(content_type)
  end

  def duration
    return 0 if created_at.blank?

    end_time = processed_at || Time.current
    (end_time - created_at).to_i
  end

  def duration_humanized
    seconds = duration
    return "0 seconds" if seconds.zero?

    parts = []
    parts << "#{seconds / 60} minutes" if seconds >= 60
    parts << "#{seconds % 60} seconds"
    parts.join(" ")
  end

  private

  def validate_file_content
    return unless file.attached?

    if file.blob.byte_size > 10.megabytes
      errors.add(:file, "is too big (max 10 MB)")
      return
    end

    return if self.class.acceptable_content_type?(file.blob.content_type)

    errors.add(:file, "must be a CSV file")
  end
end
