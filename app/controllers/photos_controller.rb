# frozen_string_literal: true

class PhotosController < ApplicationController
  before_action :set_route

  def create
    image_file = params.dig(:photo, :image)

    if image_file.blank?
      @photo = Photo.new
      @photo.errors.add(:image, "must be provided")
      render "routes/show", status: :unprocessable_entity
      return
    end

    @photo = Photo.from_upload(image_file, title: params.dig(:photo, :title))
    @photo.route = @route

    if @photo.save
      redirect_to @route, notice: "Photo uploaded successfully."
    else
      render "routes/show", status: :unprocessable_entity
    end
  rescue Photo::MissingGpsDataError => e
    @photo = Photo.new
    @photo.errors.add(:image, e.message)
    render "routes/show", status: :unprocessable_entity
  end

  private

  def set_route
    @route = Route.find(params[:route_id])
  end
end
