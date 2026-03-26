# frozen_string_literal: true

class RoutesController < ApplicationController
  def new
    @route = Route.new
  end

  def create
    gpx_file = params.dig(:route, :gpx_file)

    if gpx_file.blank?
      @route = Route.new
      @route.errors.add(:gpx_file, "must be provided")
      render :new, status: :unprocessable_entity
      return
    end

    @route = Route.from_gpx(gpx_file)

    if @route.save
      redirect_to @route, notice: "Route uploaded successfully."
    else
      render :new, status: :unprocessable_entity
    end
  rescue Route::InvalidGpxError => e
    @route = Route.new
    @route.errors.add(:gpx_file, e.message)
    render :new, status: :unprocessable_entity
  end

  def show
    @route = Route.find(params[:id])
  end
end
