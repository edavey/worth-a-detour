Feature: Photo upload
  So that I can see where on my route my photos were taken
  As a cycle tourist viewing an uploaded route
  I want to upload photos and see them displayed on my route map at their GPS location

  @javascript
  Scenario: Uploading a photo with GPS coordinates
    Given a route has been uploaded
    And I visit the route page
    When I upload a photo with EXIF GPS data
    Then I should see the photo displayed on the map
    And the photo marker should be at the correct GPS location
    And I should be able to reveal a thumbnail of the photo

  @javascript
  Scenario: Viewing photos on a route map
    Given a route has been uploaded
    And photos have been uploaded with locations along the route
    When I visit the route page
    Then I should see the route displayed on the map
    And I should see photo markers on the map

  Scenario: Uploading a photo without GPS coordinates
    Given a route has been uploaded
    And I visit the route page
    When I upload a photo without EXIF GPS data
    Then I should see an error message about missing GPS data
    And I should remain on the photo upload page
