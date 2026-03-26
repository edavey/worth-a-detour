# Requirements

## Project overview

We're building a web app in Rails to help cycle tourists find and record points of interest on or close to routes. We'll:

- plot uploaded routes on a map
- allow users to store photos and see them located on a map
- suggest candidate points of interest which are "worth a diversion" from a planned route

We are building a prototype/proof of concept in a single day as part of a hackday. However, we'll be sticking to our method of test-driven development.

## Functional requirements

### Route upload
- Users can upload routes in **GPX format only**
- Uploaded routes are plotted on a Leaflet map

### Photo storage and display
- Users can upload photos
- Photo locations are extracted from **EXIF GPS metadata only** (no manual placement)
- Photos are displayed on the map at their GPS coordinates

### Points of interest
- POI data is sourced from **OpenStreetMap via the Overpass API**
- POIs within **5km of the route** are suggested as "worth a diversion"
- Distance is measured as straight-line distance from the nearest point on the route
- POIs are **cultural, historical and social** points of interest (not practical cyclist stops)
- **Initial categories** (mapping to OSM tags): castle, museum, viewpoint, monument, archaeological_site, artwork
- Future expansion may include: art gallery, botanical garden, arboretum, stately home, National Trust property, site of natural beauty, architecturally significant building, bridge, historic event location

#### POI UI/UX
- **Trigger**: "Suggest Points of Interest" button below the map
- **Scope**: POIs are fetched based on the **visible portion of the route** in the current viewport
- **Zoom limit**: POI fetching only available at **zoom level 10 or higher** (more zoomed in) to avoid impractically large queries
- **Display**: POIs shown in an aside element and as **distinctly coloured markers** on the map
- **Marker popups**: Show name, category, and link to OpenStreetMap
- **Caching**: POI results cached in **Redis** to be polite to the Overpass API

### Authentication
- **No authentication** for this prototype - single-user mode, all data is public

## Technical architecture

- **Ruby 3.3.x** (latest stable, with YJIT)
- **Rails 8.0.x** (latest, with import maps fully mature)
- Ruby on Rails: 
	- run the local dev server outside of any container, on port 3005. Other services will run in Docker containers.
	- mise-en-place for Ruby versioning
	- use Turbo and Stimulus
	- regular JS, no typescript. I'm interested in trying Import maps, as long as it's easy to make it play nice with any third party libraries we might want to enable
	- Leaflet JS for maps
	- Shrine.rb for the file uploading
	- no CSS framework: let's make use of (or at least be inspired by) the SMACSS conventions for organising and applying our styles 
	- UI: 
		- let's use a light theme/style (none of that dark mode rubbish!)
		- be fully accessible and use HTML standards and best practices
		- responsive ( think "mobile first")
	- testing with RSpec and Cucumber/Capybara
	- pry-byebug for debugging (can you use a REPL in this way? I think so, having seen you use a Rails console)
	- linting with rubocop
	- templates with HAML
	- we won't worry about deployment for now, we'll focus on local development 

- Postgres with PostGIS in a Docker container, managed via **docker-compose.yml**
- **Redis** in a Docker container for caching (Overpass API responses)

## Backlog / Future improvements

### High priority
- **Review Stimulus controller patterns** - The map_controller.js builds HTML fragments in JavaScript (e.g., marker popups, POI list items). This works but feels a bit gross. Consider:
  - Using Turbo Frames to render HTML server-side
  - Template literals or a micro-templating approach
  - Stimulus "outlets" to communicate between controllers
  - Whether the current approach is actually fine for this use case

- **Retry with exponential backoff** - PoiService has fallback endpoints but no retry logic for transient failures

### Medium priority
- **More POI categories** - art gallery, botanical garden, stately home, National Trust, sites of natural beauty
- **POI filtering UI** - let users filter by category
- **Route editing** - trim routes, combine routes

### Low priority
- **Authentication** - if this becomes multi-user
- **Deployment** - containerise for production