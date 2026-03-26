# frozen_string_literal: true

require "exifr/jpeg"

class Photo < ApplicationRecord
  class MissingGpsDataError < StandardError; end

  include ImageUploader::Attachment(:image)

  belongs_to :route, optional: true

  validates :image_data, presence: true
  validates :latitude, presence: true,
    numericality: { greater_than_or_equal_to: -90, less_than_or_equal_to: 90,
                    message: "must be between -90 and 90" }
  validates :longitude, presence: true,
    numericality: { greater_than_or_equal_to: -180, less_than_or_equal_to: 180,
                    message: "must be between -180 and 180" }

  before_save :generate_derivatives

  # Creates a Photo from an uploaded file, extracting GPS coordinates from EXIF
  # @param file [File, ActionDispatch::Http::UploadedFile] the image file
  # @param title [String, nil] optional title for the photo
  # @return [Photo] an unsaved Photo instance
  # @raise [MissingGpsDataError] if the file has no GPS EXIF data
  def self.from_upload(file, title: nil)
    exif = extract_exif(file)
    gps = exif&.gps

    raise MissingGpsDataError, "Photo has no GPS coordinates" unless gps&.latitude && gps&.longitude

    new(
      title: title,
      latitude: gps.latitude,
      longitude: gps.longitude,
      image: file
    )
  end

  # Returns coordinates as [lat, lon] for Leaflet
  # @return [Array<Float>] [latitude, longitude]
  def coordinates
    [ latitude.to_f, longitude.to_f ]
  end

  # Returns the URL for the thumbnail derivative
  # @return [String, nil] URL to thumbnail image
  def thumbnail_url
    image_derivatives[:thumbnail]&.url
  end

  # Returns the URL for the large derivative
  # @return [String, nil] URL to large image
  def large_url
    image_derivatives[:large]&.url
  end

  class << self
    private

    def extract_exif(file)
      # Handle both File objects and ActionDispatch::Http::UploadedFile
      io = file.respond_to?(:tempfile) ? file.tempfile : file
      io.rewind if io.respond_to?(:rewind)

      EXIFR::JPEG.new(io)
    rescue EXIFR::MalformedJPEG
      nil
    ensure
      io.rewind if io.respond_to?(:rewind)
    end
  end

  private

  def generate_derivatives
    image_attacher.create_derivatives if image_attacher.cached?
  end
end
