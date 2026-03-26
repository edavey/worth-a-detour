Feature: Route upload
  So that I can visualise my route
  As a cycle tourist
  I want to upload a GPX file of my planned route and see it on a map

  @javascript
  Scenario: Uploading a short route
    Given I am on the home page
    When I upload a GPX file containing a short route
    Then I should see the route displayed on the map
    And I should see the route name
    And the map should be centred on the route

  @javascript
  Scenario: Viewing a long route
    Given a long route has been uploaded
    When I visit the route page for the long route
    Then I should see the route displayed on the map
    And I should see the route name
    And the map should be centred on the route

  Scenario: Uploading an invalid file
    Given I am on the home page
    When I upload a file that is not a valid GPX file
    Then I should see an error message
    And I should remain on the upload page
