# frozen_string_literal: true

require "net/http"
require "json"

class PoiService
  class ApiError < StandardError; end

  # Overpass API endpoints - will try in order if one fails
  # All use the same API/query format, just different hosts
  OVERPASS_ENDPOINTS = [
    "https://overpass-api.de/api/interpreter",
    "https://overpass.private.coffee/api/interpreter",
    "https://maps.mail.ru/osm/tools/overpass/api/interpreter"
  ].freeze

  CACHE_EXPIRY = 24.hours

  # Distance threshold for de-duplicating POIs with the same name (in meters)
  DEDUP_DISTANCE_THRESHOLD = 100

  # POI categories matching requirements: cultural, historical, social, landscape
  # Order matters for category priority - earlier categories are preferred
  CATEGORIES = [
    { tag: "historic", value: "castle" },
    { tag: "historic", value: "ruins" },
    { tag: "historic", value: "monument" },
    { tag: "historic", value: "archaeological_site" },
    { tag: "historic", value: "memorial" },
    { tag: "historic", value: "manor" },
    { tag: "historic", value: "milestone" },
    { tag: "tourism", value: "museum" },
    { tag: "tourism", value: "viewpoint" },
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
    area_km2 = calculate_area_km2(bounds)
    last_error = nil

    OVERPASS_ENDPOINTS.each_with_index do |endpoint, index|
      uri = URI(endpoint)

      Rails.logger.info("[POI Request] area=#{area_km2.round(1)}km² endpoint=#{uri.host}")

      begin
        response = Net::HTTP.post_form(uri, { "data" => query })

        if response.is_a?(Net::HTTPSuccess)
          return response.body
        end

        # Rate limiting (429) - don't try other endpoints, they likely share limits
        if response.code == "429"
          log_error_response(response)
          raise ApiError, "Overpass API returned #{response.code}: #{response.message}"
        end

        # Other errors - log and try next endpoint
        log_error_response(response)
        last_error = "#{endpoint}: HTTP #{response.code}"

        if index < OVERPASS_ENDPOINTS.length - 1
          Rails.logger.warn("[POI Fallback] Falling back to next endpoint after #{uri.host} failed")
        end
      rescue Net::OpenTimeout, Net::ReadTimeout, Errno::ECONNREFUSED => e
        Rails.logger.error("[POI Error] Connection failed: #{e.class} - #{e.message}")
        last_error = "#{endpoint}: #{e.message}"

        if index < OVERPASS_ENDPOINTS.length - 1
          Rails.logger.warn("[POI Fallback] Falling back to next endpoint after #{uri.host} connection error")
        end
      end
    end

    raise ApiError, "All Overpass API endpoints failed. Last error: #{last_error}"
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
      # Nodes have lat/lon directly; ways/relations have them under 'center'
      lat = element["lat"] || element.dig("center", "lat")
      lon = element["lon"] || element.dig("center", "lon")

      # Skip if we couldn't determine coordinates
      next unless lat && lon

      category = extract_category(element["tags"])
      name = element["tags"]["name"] || "Unnamed #{category}"

      {
        id: element["id"],
        name: name,
        lat: lat,
        lon: lon,
        category: category,
        osm_url: "https://www.openstreetmap.org/#{element['type']}/#{element['id']}",
        # Store priority for de-duplication (lower = better)
        _category_priority: category_priority(element["tags"])
      }
    end

    deduped_pois = deduplicate_pois(pois)

    Rails.logger.info("[POI Response] #{deduped_pois.size} POIs returned (from #{data['elements']&.size || 0} elements, #{pois.size} after parsing)")

    # Remove internal priority field before returning
    deduped_pois.map { |poi| poi.except(:_category_priority) }
  end

  def deduplicate_pois(pois)
    # Group by name, then within each group keep only one POI per ~100m area
    pois.group_by { |poi| poi[:name] }.flat_map do |_name, group|
      deduplicate_by_proximity(group)
    end
  end

  def deduplicate_by_proximity(pois)
    # Sort by category priority (prefer historic over tourism)
    sorted = pois.sort_by { |poi| poi[:_category_priority] }

    kept = []
    sorted.each do |poi|
      # Check if this POI is too close to any already-kept POI
      too_close = kept.any? do |existing|
        distance_meters(poi[:lat], poi[:lon], existing[:lat], existing[:lon]) < DEDUP_DISTANCE_THRESHOLD
      end

      kept << poi unless too_close
    end

    kept
  end

  def distance_meters(lat1, lon1, lat2, lon2)
    # Haversine formula for distance in meters
    r = 6371000 # Earth's radius in meters
    phi1 = lat1 * Math::PI / 180
    phi2 = lat2 * Math::PI / 180
    delta_phi = (lat2 - lat1) * Math::PI / 180
    delta_lambda = (lon2 - lon1) * Math::PI / 180

    a = Math.sin(delta_phi / 2)**2 +
        Math.cos(phi1) * Math.cos(phi2) * Math.sin(delta_lambda / 2)**2
    c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a))

    r * c
  end

  def category_priority(tags)
    # Return index in CATEGORIES array, or a high number for non-matching
    CATEGORIES.each_with_index do |cat, index|
      return index if tags[cat[:tag]] == cat[:value]
    end
    999
  end

  def extract_category(tags)
    CATEGORIES.each do |cat|
      return tags[cat[:value]] || cat[:value] if tags[cat[:tag]] == cat[:value]
    end
    "point of interest"
  end
end
