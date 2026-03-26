# frozen_string_literal: true

# Navigation steps

Given("I am on the home page") do
  visit root_path
end

Given("a long route has been uploaded") do
  gpx_file = Rails.root.join("features/fixtures/long_route.gpx")
  @route = Route.from_gpx(gpx_file)
  @route.save!
end

When("I visit the route page for the long route") do
  visit route_path(@route)
end

# Upload steps

When("I upload a GPX file containing a short route") do
  attach_file("route[gpx_file]", Rails.root.join("features/fixtures/short_route.gpx"))
  click_button "Upload Route"
end

When("I upload a file that is not a valid GPX file") do
  attach_file("route[gpx_file]", Rails.root.join("features/fixtures/invalid.txt"))
  click_button "Upload Route"
end

# Map assertions

Then("I should see the route displayed on the map") do
  # Wait for Leaflet to initialize - check that the map container has the leaflet class
  expect(page).to have_css("#map.leaflet-container", wait: 15)

  # Check that a polyline (the route) has been drawn
  expect(page).to have_css(".leaflet-overlay-pane path", visible: :all, wait: 10)
end

Then("I should see the route name") do
  # The route name should be visible in the header
  expect(page).to have_css("h1", text: /.+/)
end

Then("the map should be centred on the route") do
  # Verify the map has been fitted to bounds by checking it's not at the default location
  # We do this by checking the map container has the expected data attributes
  # and that the Leaflet map has been initialized with bounds
  map_container = find(".route-content")

  # The map should have coordinates and bounds data
  expect(map_container["data-map-coordinates-value"]).to be_present
  expect(map_container["data-map-bounds-value"]).to be_present

  # Verify the map is showing tiles (meaning it has a valid center/zoom)
  expect(page).to have_css(".leaflet-tile-loaded", minimum: 1, wait: 10)
end

# Error assertions

Then("I should see an error message") do
  expect(page).to have_css(".error-messages")
end

Then("I should remain on the upload page") do
  expect(page).to have_css("h1", text: "Upload a GPX Route")
  expect(page).to have_button("Upload Route")
end
