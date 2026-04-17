# frozen_string_literal: true

class CleanupImportsJob
  include Sidekiq::Job

  sidekiq_options retry: false, queue: "default"

  def perform
    old_imports = Import.where(created_at: ...30.days.ago)

    count = old_imports.count
    return if count.zero?

    old_imports.find_each(&:destroy)

    Rails.logger.info "[Cleanup] Deleted #{count} old imports and their associated data."
  end
end
