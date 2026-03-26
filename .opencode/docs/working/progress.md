# Progress Journal

## 2026-03-26 (Evening - POI improvements)

### What we did
- **Investigated missing POI** - St Briavels Castle (important Norman castle, now YHA hostel):
  - Queried Overpass API directly to understand OSM tagging
  - Discovered castle is tagged `historic=ruins` + `ruins=castle`, not `historic=castle`
  - Also tagged as `tourism=hostel` (its current use)

- **Expanded POI categories** (commit `5a8c35e`):
  - Added `historic=ruins` - captures castles like St Briavels
  - Added `historic=memorial` - war memorials etc (13 in test area)
  - Added `historic=manor` - manor houses
  - Added `historic=milestone` - historic road milestones

- **Unnamed POI handling**:
  - POIs without `name` tag now display as "Unnamed viewpoint" etc
  - Previously filtered out - now included with fallback label

- **De-duplication** (same feature mapped multiple ways):
  - POIs with same name within 100m are de-duplicated
  - Prefers historic tags over tourism (so ruins beats hostel)
  - Uses Haversine formula for accurate distance

- **Fallback Overpass endpoints** (commit `fdeaff1`):
  - Primary: `overpass-api.de`
  - Fallback 1: `overpass.private.coffee`
  - Fallback 2: `maps.mail.ru`
  - 429 rate limit fails immediately (shared limits)
  - 5xx and connection errors trigger fallback
  - Logs warnings when falling back

### Git commits this session
```
fdeaff1 Add fallback Overpass API endpoints for reliability
5a8c35e Expand POI categories and add de-duplication
```

### All tests passing
- 68 RSpec examples
- 10 Cucumber scenarios (52 steps)

### Backlog
- Retry with exponential backoff (deferred)
- Review Stimulus controller patterns - HTML fragments in JS feel a bit gross

---

## 2026-03-26 (Afternoon - POI feature complete)

### What we did
- **POI suggestions feature complete**:
  - PoiService to fetch POIs from Overpass API with Redis caching (24hr expiry)
  - RoutesController#pois endpoint returning JSON with POI data
  - Stimulus map controller extended for POI functionality:
    - Zoom tracking with button enable/disable at zoom level 10+
    - Fetch POIs for visible viewport bounds
    - Display POI markers (orange) distinct from photo markers (blue)
    - Popup with name, category, and OpenStreetMap link
    - POI list panel updates
  - Full Cucumber acceptance tests (4 scenarios, 22 steps)

- **Key components**:
  - `PoiService#fetch_pois(bounds)` - queries Overpass API, caches in Redis
  - `RoutesController#pois` - JSON endpoint with bounds validation
  - `map_controller.js` - extended with POI targets, zoom tracking, marker display
  - POI section with button, zoom message, and results panel

- **UI improvements**:
  - Moved POI controls out of map container to own section (was hidden behind map)
  - Restructured view: `.route-content` wrapper contains map and POI section
  - POI section styled with background, proper spacing

### Discoveries
- **Stimulus targets must be inside controller element** - moved controller to parent `.route-content`
- **Capybara visibility** - Leaflet divIcon markers need `visible: :all` for checks
- **WebMock for Cucumber** - need `require 'webmock/cucumber'` and `allow_localhost: true`
- **Leaflet map reference** - stored at `element._leaflet_map` for test access
- **Zoom events** - must manually fire `zoomend` after `setZoom()` in tests

### All tests passing
- 56 RSpec examples (Route, Photo, PoiService, request specs)
- 10 Cucumber scenarios (52 steps)

### POI feature complete!

Users can now:
- View the route on the map
- Zoom in to level 10+ to enable POI suggestions
- Click "Suggest Points of Interest" to fetch nearby POIs
- See POI markers (orange) on the map
- Click markers to see name, category, and OSM link
- View POI list in the aside panel

---

## 2026-03-26 (Afternoon - Photo feature)

### What we did
- **Photo upload feature complete**:
  - Photo model with EXIF GPS extraction using `exifr` gem
  - Shrine configured for image uploads with validation
  - Photos controller with index, new, create, show actions
  - Photo markers displayed on maps (both photo show and route show pages)
  - 3 Cucumber scenarios for photo upload (12 RSpec examples)

- **Key components**:
  - `Photo.from_upload(file)` - extracts GPS from EXIF, raises `MissingGpsDataError` if none
  - `ImageUploader` - Shrine uploader with MIME type and size validation
  - Map controller extended to support markers, center, and zoom values
  - Route model now `has_many :photos`

### Discoveries
- **EXIFR handles ActionDispatch::Http::UploadedFile** - need to use `.tempfile` attribute
- **Shrine MIME type detection** - works automatically with `determine_mime_type` plugin
- **Leaflet marker visibility** - need `visible: :all` in Capybara checks

### All tests passing
- 44 RSpec examples (Route model + Photo model + request specs)
- 6 Cucumber scenarios (27 steps)

### Next steps
- POI suggestions from OpenStreetMap Overpass API
- Display POIs within 5km of route on map

---

## 2026-03-26 (Afternoon - continued)

### What we did
- **Committed routes controller** (commit `ff4cdb0`):
  - `GET /routes/new` - Upload form (also root path)
  - `POST /routes` - Process upload, create route, redirect to show
  - `GET /routes/:id` - Display route with stats and map
  - 7 request specs covering success and error paths

- **Committed Leaflet map display** (commit `a627871`):
  - Stimulus `map_controller.js` with Leaflet integration
  - Polyline drawing from route coordinates
  - Auto-fit bounds with padding
  - Responsive map heights (400/500/600px)

- **Cucumber acceptance tests passing**:
  - 3 scenarios with `@javascript` tag for Selenium
  - Upload short route, view long route, invalid file handling
  - Step definitions verifying map initialization and polyline rendering

### Discoveries
- **Propshaft doesn't process CSS @import** - had to inline all CSS into application.css
- **Selenium WebDriver** with Firefox works for JS testing
- **Capybara visibility** - Leaflet elements need `visible: :all` for some checks
- **Test environment** needs `config.public_file_server.enabled = true` for assets

### Git commits this session
```
a627871 Add Leaflet map display with Cucumber acceptance tests
ff4cdb0 Add routes controller with upload form and show page
c390697 Add Route model with GPX parsing and PostGIS geometry
fbcff58 Add cucumber feature: upload and view GPX
7d642a5 Set up Rails 8 project
```

### All tests passing
- 22 RSpec examples (Route model + request specs)
- 3 Cucumber scenarios (14 steps)

### Route Upload feature complete!

The first user story is now fully implemented:
- User can upload a GPX file
- Route is displayed on an interactive Leaflet map
- Map is auto-centered on the route
- Route name and stats (distance, elevation) shown
- Error handling for invalid files

---

## 2026-03-26 (Afternoon)

### What we did
- **Committed Route model implementation** (commit `88ef9ed`):
  - `Route.from_gpx(file)` - parses GPX files, extracts name/description/trackpoints
  - `#coordinates` - returns `[[lat, lon], ...]` for Leaflet polylines
  - `#bounds` - returns `[[south, west], [north, east]]` for Leaflet fitBounds
  - Calculates distance (km) and total elevation ascent (m)
  - PostGIS `line_string` column with `geographic: true, srid: 4326` for accurate distance calculations
  - `Route::InvalidGpxError` for validation
  - Falls back to filename if no name element in GPX
  - 15 RSpec examples all passing

- **Test fixtures created**:
  - `short_route.gpx` - 1047 trackpoints, Severn Estuary area
  - `long_route.gpx` - 11222 trackpoints, Geneva to South of France
  - `no_name_route.gpx` - for filename fallback test
  - `route_with_description.gpx` - for description extraction
  - `route_with_elevation.gpx` - known elevations (100→150→120→200) for ascent calculation test
  - `invalid.txt` - for error handling

### Discoveries
- PostGIS uses lon/lat order (opposite of GPX's lat/lon) - must swap during import
- `RGeo::Geographic.spherical_factory` provides accurate distance calculations in metres
- GPX namespace handling needed for both 1.0 and 1.1 versions
- Elevation calculation sums only positive differences (ascent, not total elevation change)

### Git commits this session
```
88ef9ed Add Route model with GPX parsing and PostGIS geometry
fbcff58 Add cucumber feature: upload and view GPX
7d642a5 Set up Rails 8 project
```

### Next steps
1. Add routes controller and upload form
2. Add route show page with Leaflet map
3. Add map bounds/centering and route name display
4. Implement Cucumber step definitions

---

## 2026-03-26 (Morning)

### What we did
- Completed Rails project setup with all specified architecture choices:
  - **Ruby 3.3.11** via mise-en-place
  - **Rails 8.1.3** with Turbo, Stimulus, and Import maps
  - **PostgreSQL 16 + PostGIS 3.4** in Docker (port 5433 to avoid conflicts)
  - **Leaflet JS** pinned via importmap, CSS loaded from CDN
  - **HAML templates** - converted application layout
  - **SMACSS-inspired CSS** structure with base/layout/modules/state directories
  - **RSpec + Cucumber** for testing
  - **RuboCop** with Rails Omakase style
  - **Shrine** for file uploads (gem added, not yet configured)
  - **pry-byebug** for debugging
  - Server configured to run on **port 3005**

- Resolved issues:
  - PostGIS tiger geocoder extensions were polluting the schema - switched to structure.sql
  - Local psql vs Docker PostgreSQL version mismatch - removed incompatible settings
  - Port conflict with local PostgreSQL - moved Docker to port 5433

- All tests pass (0 examples, but infrastructure working)
- RuboCop passes with no offenses

### Project structure
```
worth-a-diversion/
├── .mise.toml                 # Ruby 3.3.11
├── docker-compose.yml         # PostGIS on port 5433
├── app/
│   ├── assets/stylesheets/   # SMACSS structure
│   │   ├── base/
│   │   ├── layout/
│   │   ├── modules/
│   │   └── state/
│   ├── javascript/           # Stimulus controllers
│   └── views/layouts/        # HAML layout
├── features/                  # Cucumber tests
└── spec/                      # RSpec tests
```

### Commands to get started
```bash
docker-compose up -d           # Start PostGIS
bin/rails server               # Start on port 3005
bundle exec rspec              # Run unit tests
bundle exec cucumber           # Run acceptance tests
bin/rubocop                    # Lint code
```

### Next steps
1. Define the first user story/feature
2. Write Cucumber acceptance test
3. Implement Route model with GPX parsing
4. Create basic map view with Leaflet

---

## 2026-03-25 (Evening)

### What we did
- Set up project documentation structure with `instructions.md` as the entry point
- Reviewed and corrected file paths in `instructions.md`
- Completed requirements analysis, clarifying:
  - **Route format**: GPX only
  - **Photo locations**: EXIF GPS data only
  - **POI source**: OpenStreetMap/Overpass API
  - **Diversion threshold**: 5km from route
  - **Authentication**: None (single-user prototype)
  - **Ruby**: 3.3.x
  - **Rails**: 8.0.x
  - **POI focus**: Cultural, historical, social (not practical cyclist stops)
  - **Initial POI categories**: castle, museum, viewpoint, monument, archaeological_site, artwork
- Updated `requirements.md` with these clarifications

### Notes
- This is a hackday prototype - we're building a proof of concept in one day
- We'll still follow TDD despite the time pressure
