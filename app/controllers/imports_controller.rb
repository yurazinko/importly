# frozen_string_literal: true

class ImportsController < ApplicationController
  def index
    @imports = Import.order(created_at: :desc)
                     .page(params[:page])
                     .per(10)
  end

  def show
    @import = Import.find(params[:id])
    @import_rows = @import.import_rows
                          .order(:row_number)
                          .page(params[:page])
                          .per(50)
  end

  def new
    @import = Import.new
  end

  def create
    service = Imports::Creator.new(import_params)

    if service.call
      redirect_to service.import, notice: "Import started successfully."
    else
      redirect_to new_import_path, alert: service.errors.join(", ")
    end
  end

  private

  def import_params
    params.expect(import: [:file])
  end
end
