# frozen_string_literal: true

class ImportAffiliatesJob
  include Sidekiq::Job

  queue_as :default

  def perform(import_id)
    import = Import.find_by(id: import_id)
    return unless import
    return if import.status != "pending"

    Imports::Processor.new(import.id).call
  end
end
