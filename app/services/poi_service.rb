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

    Rails.cache.fetch(cache_key, expires_in: CACHE_EXPIRY) do
      query = build_query(bounds)
      response = execute_query(query)
      parse_response(response)
    end
  end

  private

  def cache_key_for(bounds)
    # Round to 2 decimal places to improve cache hit rate
    rounded = bounds.transform_values { |v| v.round(2) }
    "pois/#{rounded[:south]},#{rounded[:west]},#{rounded[:north]},#{rounded[:east]}"
  end

  def build_query(bounds)
    bbox = "#{bounds[:south]},#{bounds[:west]},#{bounds[:north]},#{bounds[:east]}"

    category_queries = CATEGORIES.map do |cat|
      "node[\"#{cat[:tag]}\"=\"#{cat[:value]}\"](#{bbox});"
    end.join("\n")

    <<~OVERPASS
      [out:json][timeout:25];
      (
        #{category_queries}
      );
      out body;
    OVERPASS
  end

  def execute_query(query)
    uri = URI(OVERPASS_API_URL)

    response = Net::HTTP.post_form(uri, { "data" => query })

    unless response.is_a?(Net::HTTPSuccess)
      raise ApiError, "Overpass API returned #{response.code}: #{response.message}"
    end

    response.body
  rescue Net::OpenTimeout, Net::ReadTimeout, Errno::ECONNREFUSED => e
    raise ApiError, "Overpass API connection error: #{e.message}"
  end

  def parse_response(body)
    data = JSON.parse(body)

    data["elements"].filter_map do |element|
      next unless element["tags"]&.key?("name")

      {
        id: element["id"],
        name: element["tags"]["name"],
        lat: element["lat"],
        lon: element["lon"],
        category: extract_category(element["tags"]),
        osm_url: "https://www.openstreetmap.org/#{element['type']}/#{element['id']}"
      }
    end
  end

  def extract_category(tags)
    CATEGORIES.each do |cat|
      return tags[cat[:value]] || cat[:value] if tags[cat[:tag]] == cat[:value]
    end
    "point of interest"
  end
end
