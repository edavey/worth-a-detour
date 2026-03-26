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

  def pois
    @route = Route.find(params[:id])

    bounds = extract_bounds
    return render_bounds_error unless bounds

    pois = PoiService.new.fetch_pois(bounds)
    render json: { pois: pois }
  rescue PoiService::ApiError => e
    render json: { error: e.message }, status: :service_unavailable
  end

  private

  def extract_bounds
    required = %i[south west north east]
    return nil unless required.all? { |key| params[key].present? }

    {
      south: params[:south].to_f,
      west: params[:west].to_f,
      north: params[:north].to_f,
      east: params[:east].to_f
    }
  end

  def render_bounds_error
    render json: { error: "Missing required bounds parameters (south, west, north, east)" }, status: :bad_request
  end
end
