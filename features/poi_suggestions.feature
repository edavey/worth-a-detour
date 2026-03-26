Feature: Points of Interest suggestions
  So that I can discover interesting places to visit near my route
  As a cycle tourist viewing an uploaded route
  I want to see suggested points of interest that are worth a diversion

  Background:
    Given a route has been uploaded

  @javascript
  Scenario: Requesting POI suggestions for visible route section
    Given I am viewing the route at zoom level 12
    When I click "Suggest Points of Interest"
    Then I should see a list of nearby points of interest
    And I should see POI markers on the map
    And the POI markers should be a different colour to photo markers

  @javascript
  Scenario: Viewing POI details
    Given I am viewing the route at zoom level 12
    And POIs have been suggested for the visible area
    When I click on a POI marker
    Then I should see a popup with the POI name
    And I should see the POI category
    And I should see a link to view on OpenStreetMap

  @javascript
  Scenario: Zoomed out too far for POI suggestions
    Given I am viewing the route at zoom level 8
    Then the "Suggest Points of Interest" button should be disabled
    And I should see a message about zooming in

  @javascript
  Scenario: No POIs found in the visible area
    Given I am viewing the route at zoom level 12
    And there are no POIs near the visible route section
    When I click "Suggest Points of Interest"
    Then I should see a message indicating no POIs were found
