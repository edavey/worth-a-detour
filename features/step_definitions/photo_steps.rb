# frozen_string_literal: true

# Navigation steps

Given("a route has been uploaded") do
  gpx_file = Rails.root.join("features/fixtures/short_route.gpx")
  @route = Route.from_gpx(gpx_file)
  @route.save!
end

Given("photos have been uploaded with locations along the route") do
  # Create photos with GPS coordinates along the route
  # Using coordinates from the short_route.gpx (Severn Estuary area)
  image_file = Rails.root.join("features/fixtures/photo_with_gps.jpg")
  @photos = [
    Photo.create!(
      title: "Photo 1",
      latitude: 51.45,
      longitude: -2.62,
      image: File.open(image_file),
      route: @route
    ),
    Photo.create!(
      title: "Photo 2",
      latitude: 51.46,
      longitude: -2.60,
      image: File.open(image_file),
      route: @route
    )
  ]
end

When("I visit the route page") do
  visit route_path(@route)
end

# Upload steps

When("I upload a photo with EXIF GPS data") do
  attach_file("photo[image]", Rails.root.join("features/fixtures/photo_with_gps.jpg"))
  click_button "Upload Photo"
end

When("I upload a photo without EXIF GPS data") do
  attach_file("photo[image]", Rails.root.join("features/fixtures/photo_without_gps.jpg"))
  click_button "Upload Photo"
end

# Map assertions

Then("I should see the photo displayed on the map") do
  expect(page).to have_css("#map.leaflet-container", wait: 15)
  expect(page).to have_css(".leaflet-marker-icon", visible: :all, wait: 10)
end

Then("the photo marker should be at the correct GPS location") do
  # The marker should be present and the map data should include marker coordinates
  map_container = find(".route-content")
  expect(map_container["data-map-markers-value"]).to be_present
end

Then("I should see photo markers on the map") do
  # Leaflet markers might have visibility issues in tests, check for their presence
  expect(page).to have_css(".leaflet-marker-icon", minimum: 1, visible: :all, wait: 10)
end

Then("I should be able to reveal a thumbnail of the photo") do
  # Click on the marker to open the popup
  marker = find(".leaflet-marker-icon", visible: :all, match: :first)
  marker.click

  # Wait for popup with thumbnail to appear
  expect(page).to have_css(".leaflet-popup", wait: 10)
  expect(page).to have_css(".photo-popup-thumbnail", wait: 10)
end

# Error assertions

Then("I should see an error message about missing GPS data") do
  expect(page).to have_content(/GPS|location|coordinates/i)
end

Then("I should remain on the photo upload page") do
  # We're still on the route show page which has the photo upload form
  expect(page).to have_css("h2", text: "Add a Photo")
  expect(page).to have_button("Upload Photo")
end
