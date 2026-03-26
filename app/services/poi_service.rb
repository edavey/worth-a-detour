# frozen_string_literal: true

require "net/http"
require "json"

class PoiService
  class ApiError < StandardError; end

  # Overpass API endpoint - implementation detail, not exposed in public interface
  OVERPASS_API_URL = "https://overpass-api.de/api/interpreter"
  CACHE_EXPIRY = 24.hours

  # POI categories matching requirements: cultural, historical, social
  CATEGORIES = [
    { tag: "historic", value: "castle" },
    { tag: "tourism", value: "museum" },
    { tag: "tourism", value: "viewpoint" },
    { tag: "historic", value: "monument" },
    { tag: "historic", value: "archaeological_site" },
    { tag: "tourism", value: "artwork" }
  ].freeze

  # Fetches POIs within the given bounding box
  # @param bounds [Hash] { south:, west:, north:, east: }
  # @return [Array<Hash>] Array of POI hashes with :id, :name, :lat, :lon, :category, :osm_url
  def fetch_pois(bounds)
    cache_key = cache_key_for(bounds)
    rounded_bounds = rounded_bounds_for(bounds)

    # Check cache manually so we can log hit/miss
    cached_result = Rails.cache.read(cache_key)
    if cached_result
      log_cache_hit(cache_key, bounds, rounded_bounds, cached_result.size)
      return cached_result
    end

    log_cache_miss(cache_key, bounds, rounded_bounds)

    query = build_query(bounds)
    response = execute_query(query, bounds)
    pois = parse_response(response)

    Rails.cache.write(cache_key, pois, expires_in: CACHE_EXPIRY)
    pois
  end

  private

  def rounded_bounds_for(bounds)
    bounds.transform_values { |v| v.round(2) }
  end

  def cache_key_for(bounds)
    rounded = rounded_bounds_for(bounds)
    "pois/#{rounded[:south]},#{rounded[:west]},#{rounded[:north]},#{rounded[:east]}"
  end

  def log_cache_hit(cache_key, bounds, rounded_bounds, poi_count)
    Rails.logger.info(
      "[POI Cache HIT] key=#{cache_key} " \
      "original_bounds=#{format_bounds(bounds)} " \
      "rounded_bounds=#{format_bounds(rounded_bounds)} " \
      "cached_pois=#{poi_count}"
    )
  end

  def log_cache_miss(cache_key, bounds, rounded_bounds)
    Rails.logger.info(
      "[POI Cache MISS] key=#{cache_key} " \
      "original_bounds=#{format_bounds(bounds)} " \
      "rounded_bounds=#{format_bounds(rounded_bounds)}"
    )
  end

  def format_bounds(bounds)
    "(S:#{bounds[:south]}, W:#{bounds[:west]}, N:#{bounds[:north]}, E:#{bounds[:east]})"
  end

  def build_query(bounds)
    bbox = "#{bounds[:south]},#{bounds[:west]},#{bounds[:north]},#{bounds[:east]}"

    # Query nodes, ways, and relations for each category
    # Ways/relations capture POIs mapped as building outlines (castles, museums, etc.)
    category_queries = CATEGORIES.flat_map do |cat|
      [
        "node[\"#{cat[:tag]}\"=\"#{cat[:value]}\"](#{bbox});",
        "way[\"#{cat[:tag]}\"=\"#{cat[:value]}\"](#{bbox});",
        "relation[\"#{cat[:tag]}\"=\"#{cat[:value]}\"](#{bbox});"
      ]
    end.join("\n")

    # 'out center body' returns centroid coordinates for ways/relations
    <<~OVERPASS
      [out:json][timeout:25];
      (
        #{category_queries}
      );
      out center body;
    OVERPASS
  end

  def execute_query(query, bounds)
    uri = URI(OVERPASS_API_URL)
    area_km2 = calculate_area_km2(bounds)

    Rails.logger.info("[POI Request] area=#{area_km2.round(1)}km² endpoint=#{uri.host}")

    response = Net::HTTP.post_form(uri, { "data" => query })

    unless response.is_a?(Net::HTTPSuccess)
      log_error_response(response)
      raise ApiError, "Overpass API returned #{response.code}: #{response.message}"
    end

    response.body
  rescue Net::OpenTimeout, Net::ReadTimeout, Errno::ECONNREFUSED => e
    Rails.logger.error("[POI Error] Connection failed: #{e.class} - #{e.message}")
    raise ApiError, "Overpass API connection error: #{e.message}"
  end

  def log_error_response(response)
    # Extract any error message from body if present
    error_details = if response.body.present? && response.body.length < 500
                      response.body.gsub(/\s+/, " ").strip
    else
                      "(no message body)"
    end

    Rails.logger.error(
      "[POI Error] HTTP #{response.code} #{response.message}: #{error_details}"
    )
  end

  def calculate_area_km2(bounds)
    # Calculate approximate area using simple degree-to-km conversion
    lat_diff = bounds[:north] - bounds[:south]
    lon_diff = bounds[:east] - bounds[:west]
    avg_lat = (bounds[:north] + bounds[:south]) / 2.0

    # ~111km per degree latitude, longitude varies with latitude
    lat_km = lat_diff * 111.0
    lon_km = lon_diff * 111.0 * Math.cos(avg_lat * Math::PI / 180)

    lat_km * lon_km
  end

  def parse_response(body)
    data = JSON.parse(body)

    pois = data["elements"].filter_map do |element|
      next unless element["tags"]&.key?("name")

      # Nodes have lat/lon directly; ways/relations have them under 'center'
      lat = element["lat"] || element.dig("center", "lat")
      lon = element["lon"] || element.dig("center", "lon")

      # Skip if we couldn't determine coordinates
      next unless lat && lon

      {
        id: element["id"],
        name: element["tags"]["name"],
        lat: lat,
        lon: lon,
        category: extract_category(element["tags"]),
        osm_url: "https://www.openstreetmap.org/#{element['type']}/#{element['id']}"
      }
    end

    Rails.logger.info("[POI Response] #{pois.size} POIs returned (from #{data['elements']&.size || 0} elements)")

    pois
  end

  def extract_category(tags)
    CATEGORIES.each do |cat|
      return tags[cat[:value]] || cat[:value] if tags[cat[:tag]] == cat[:value]
    end
    "point of interest"
  end
end
