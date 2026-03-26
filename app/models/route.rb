# frozen_string_literal: true

class Route < ApplicationRecord
  class InvalidGpxError < StandardError; end

  has_many :photos, dependent: :nullify

  validates :name, presence: true
  validates :geometry, presence: true
  validates :gpx_data, presence: true

  # Creates a Route from a GPX file
  # @param file [Pathname, File, StringIO] the GPX file to parse
  # @return [Route] an unsaved Route instance
  # @raise [InvalidGpxError] if the file is not valid GPX
  def self.from_gpx(file)
    gpx_data = file.respond_to?(:read) ? file.read : File.read(file)
    filename = extract_filename(file)

    doc = parse_gpx(gpx_data)
    trackpoints = extract_trackpoints(doc)

    raise InvalidGpxError, "No trackpoints found in GPX file" if trackpoints.empty?

    new(
      name: extract_name(doc) || filename,
      description: extract_description(doc),
      gpx_data: gpx_data,
      geometry: build_geometry(trackpoints),
      distance_in_km: calculate_distance(trackpoints),
      elevation_in_meters: calculate_elevation(trackpoints)
    )
  end

  # Returns coordinates as [lat, lon] pairs for Leaflet
  # @return [Array<Array<Float>>] array of [lat, lon] coordinate pairs
  def coordinates
    return [] unless geometry

    geometry.points.map { |point| [ point.y, point.x ] }
  end

  # Returns bounds as [[south, west], [north, east]] for Leaflet fitBounds
  # @return [Array<Array<Float>>] [[south, west], [north, east]]
  def bounds
    return nil unless geometry

    coords = coordinates
    lats = coords.map(&:first)
    lons = coords.map(&:last)

    [ [ lats.min, lons.min ], [ lats.max, lons.max ] ]
  end

  class << self
    private

    def extract_filename(file)
      path = file.respond_to?(:path) ? file.path : file.to_s
      File.basename(path, ".*")
    end

    def parse_gpx(gpx_data)
      doc = Nokogiri::XML(gpx_data)
      raise InvalidGpxError, "Invalid XML" unless doc.errors.empty?
      raise InvalidGpxError, "Not a GPX file" unless doc.root&.name == "gpx"

      doc
    end

    def extract_trackpoints(doc)
      # Handle both GPX 1.0 and 1.1 namespaces
      namespaces = doc.collect_namespaces
      ns = namespaces.values.find { |v| v.include?("topografix.com/GPX") }

      if ns
        doc.xpath("//xmlns:trkpt", "xmlns" => ns)
      else
        doc.xpath("//trkpt")
      end
    end

    def extract_name(doc)
      namespaces = doc.collect_namespaces
      ns = namespaces.values.find { |v| v.include?("topografix.com/GPX") }

      name_element = if ns
        doc.at_xpath("//xmlns:trk/xmlns:name", "xmlns" => ns) ||
          doc.at_xpath("//xmlns:metadata/xmlns:name", "xmlns" => ns)
      else
        doc.at_xpath("//trk/name") || doc.at_xpath("//metadata/name")
      end

      name_element&.text&.strip.presence
    end

    def extract_description(doc)
      namespaces = doc.collect_namespaces
      ns = namespaces.values.find { |v| v.include?("topografix.com/GPX") }

      desc_element = if ns
        doc.at_xpath("//xmlns:trk/xmlns:desc", "xmlns" => ns) ||
          doc.at_xpath("//xmlns:metadata/xmlns:desc", "xmlns" => ns)
      else
        doc.at_xpath("//trk/desc") || doc.at_xpath("//metadata/desc")
      end

      desc_element&.text&.strip.presence
    end

    def build_geometry(trackpoints)
      factory = RGeo::Geographic.spherical_factory(srid: 4326)

      points = trackpoints.map do |trkpt|
        lat = trkpt["lat"].to_f
        lon = trkpt["lon"].to_f
        factory.point(lon, lat) # PostGIS uses lon, lat order
      end

      factory.line_string(points)
    end

    def calculate_distance(trackpoints)
      return 0 if trackpoints.length < 2

      factory = RGeo::Geographic.spherical_factory(srid: 4326)
      total_distance = 0.0

      trackpoints.each_cons(2) do |pt1, pt2|
        point1 = factory.point(pt1["lon"].to_f, pt1["lat"].to_f)
        point2 = factory.point(pt2["lon"].to_f, pt2["lat"].to_f)
        total_distance += point1.distance(point2)
      end

      (total_distance / 1000).round # Convert to km
    end

    def calculate_elevation(trackpoints)
      elevations = trackpoints.map do |trkpt|
        ele = trkpt.at_xpath("xmlns:ele", "xmlns" => trkpt.namespace&.href) ||
              trkpt.at_xpath("ele")
        ele&.text&.to_f
      end.compact

      return 0 if elevations.length < 2

      total_ascent = 0.0
      elevations.each_cons(2) do |ele1, ele2|
        diff = ele2 - ele1
        total_ascent += diff if diff > 0
      end

      total_ascent.round
    end
  end
end
