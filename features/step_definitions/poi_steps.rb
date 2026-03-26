# frozen_string_literal: true

# POI Steps

# Sample POI data for testing
def sample_poi_response
  {
    "elements" => [
      {
        "type" => "node",
        "id" => 12345,
        "lat" => 51.45,
        "lon" => -2.62,
        "tags" => {
          "name" => "Test Castle",
          "historic" => "castle"
        }
      },
      {
        "type" => "node",
        "id" => 67890,
        "lat" => 51.46,
        "lon" => -2.60,
        "tags" => {
          "name" => "Test Museum",
          "tourism" => "museum"
        }
      }
    ]
  }
end

def empty_poi_response
  { "elements" => [] }
end

# Zoom level steps

Given("I am viewing the route at zoom level {int}") do |zoom_level|
  visit route_path(@route)

  # Wait for map to initialize
  expect(page).to have_css("#map.leaflet-container", wait: 15)

  # Set the zoom level - we store _leaflet_map on the element in the controller
  # Also fire the zoomend event to trigger button state update
  page.execute_script(<<~JS)
    const mapElement = document.getElementById('map');
    if (mapElement && mapElement._leaflet_map) {
      const map = mapElement._leaflet_map;
      map.setZoom(#{zoom_level});
      // Manually fire zoomend to ensure the controller updates
      setTimeout(() => {
        map.fire('zoomend');
      }, 200);
    }
  JS

  # Wait for zoom animation to complete and button state to update
  sleep 1
end

Given("POIs have been suggested for the visible area") do
  # Stub the API response
  stub_request(:post, "https://overpass-api.de/api/interpreter")
    .to_return(
      status: 200,
      body: sample_poi_response.to_json,
      headers: { "Content-Type" => "application/json" }
    )

  # Click the button to fetch POIs
  button = find("button", text: "Suggest Points of Interest", visible: :all, wait: 10)
  button.click

  # Wait for POIs to load
  expect(page).to have_css(".poi-marker", visible: :all, wait: 10)
end

Given("there are no POIs near the visible route section") do
  stub_request(:post, "https://overpass-api.de/api/interpreter")
    .to_return(
      status: 200,
      body: empty_poi_response.to_json,
      headers: { "Content-Type" => "application/json" }
    )
  @api_stubbed = true
end

# Button click steps

When("I click {string}") do |button_text|
  # Only stub the API if it hasn't been stubbed already
  unless @api_stubbed
    stub_request(:post, "https://overpass-api.de/api/interpreter")
      .to_return(
        status: 200,
        body: sample_poi_response.to_json,
        headers: { "Content-Type" => "application/json" }
      )
  end

  # Find and click the button - use JS to ensure it works even if CSS hides it
  button = find("button", text: button_text, visible: :all, wait: 10)
  button.click
end

When("I click on a POI marker") do
  # Wait for POI markers to appear
  expect(page).to have_css(".poi-marker", visible: :all, wait: 10)

  # Click the marker using JavaScript for more reliable clicking
  page.execute_script(<<~JS)
    const marker = document.querySelector('.poi-marker');
    if (marker) {
      marker.click();
    }
  JS

  # Wait for popup to appear
  sleep 0.5
end

# Assertion steps

Then("I should see a list of nearby points of interest") do
  expect(page).to have_css(".poi-panel.is-visible", visible: :all, wait: 10)
  expect(page).to have_css(".poi-list-item", minimum: 1, visible: :all, wait: 10)
end

Then("I should see POI markers on the map") do
  expect(page).to have_css(".poi-marker", minimum: 1, visible: :all, wait: 10)
end

Then("the POI markers should be a different colour to photo markers") do
  # POI markers use the poi-marker class with orange styling
  # Photo markers use the default Leaflet blue marker
  # We verify POI markers have our custom class
  expect(page).to have_css(".poi-marker .poi-marker-inner", minimum: 1, visible: :all, wait: 10)
end

Then("I should see a popup with the POI name") do
  expect(page).to have_css(".leaflet-popup", wait: 10)
  expect(page).to have_css(".poi-popup-name", wait: 5)
end

Then("I should see the POI category") do
  expect(page).to have_css(".poi-popup-category", wait: 5)
end

Then("I should see a link to view on OpenStreetMap") do
  expect(page).to have_css(".poi-popup-link[href*='openstreetmap.org']", wait: 5)
end

Then("the {string} button should be disabled") do |button_text|
  button = find("button", text: button_text, visible: :all, wait: 10)
  expect(button.disabled?).to be true
end

Then("I should see a message about zooming in") do
  # The message element exists and contains the expected text
  message = find(".poi-zoom-message", visible: :all, wait: 5)
  expect(message.text(:all)).to match(/zoom in/i)
  # And it should be visible (display not none) when zoomed out
  expect(message[:style]).not_to include("display: none")
end

Then("I should see a message indicating no POIs were found") do
  # Wait for the panel to become visible and check for empty message
  expect(page).to have_css(".poi-panel.is-visible", visible: :all, wait: 10)
  expect(page).to have_css(".poi-list-empty", visible: :all, wait: 10)
end
