# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Routes", type: :request do
  describe "GET /routes/new" do
    it "renders the upload form" do
      get new_route_path

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Upload")
    end
  end

  describe "POST /routes" do
    context "with a valid GPX file" do
      let(:gpx_file) { fixture_file_upload("short_route.gpx", "application/gpx+xml") }

      it "creates a route and redirects to show page" do
        expect {
          post routes_path, params: { route: { gpx_file: gpx_file } }
        }.to change(Route, :count).by(1)

        expect(response).to redirect_to(route_path(Route.last))
      end

      it "sets a success flash message" do
        post routes_path, params: { route: { gpx_file: gpx_file } }

        expect(flash[:notice]).to be_present
      end
    end

    context "with an invalid file" do
      let(:invalid_file) { fixture_file_upload("invalid.txt", "text/plain") }

      it "does not create a route" do
        expect {
          post routes_path, params: { route: { gpx_file: invalid_file } }
        }.not_to change(Route, :count)
      end

      it "re-renders the form with an error" do
        post routes_path, params: { route: { gpx_file: invalid_file } }

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.body).to include("Upload")
      end
    end

    context "with no file" do
      it "re-renders the form with an error" do
        post routes_path, params: { route: {} }

        expect(response).to have_http_status(:unprocessable_entity)
      end
    end
  end

  describe "GET /routes/:id" do
    let(:route) { Route.from_gpx(file_fixture("short_route.gpx")).tap(&:save!) }

    it "renders the route show page" do
      get route_path(route)

      expect(response).to have_http_status(:success)
      expect(Capybara.string(response.body)).to have_content(route.name)
    end
  end

  describe "GET /routes/:id/pois" do
    let(:route) { Route.from_gpx(file_fixture("short_route.gpx")).tap(&:save!) }
    let(:bounds) { { south: 51.0, west: -1.5, north: 51.5, east: -1.0 } }
    let(:poi_service) { instance_double(PoiService) }
    let(:sample_pois) do
      [
        {
          id: 12345,
          name: "Test Castle",
          lat: 51.25,
          lon: -1.25,
          category: "castle",
          osm_url: "https://www.openstreetmap.org/node/12345"
        },
        {
          id: 67890,
          name: "Test Museum",
          lat: 51.3,
          lon: -1.2,
          category: "museum",
          osm_url: "https://www.openstreetmap.org/node/67890"
        }
      ]
    end

    before do
      allow(PoiService).to receive(:new).and_return(poi_service)
    end

    context "with valid bounds" do
      before do
        allow(poi_service).to receive(:fetch_pois).with(bounds).and_return(sample_pois)
      end

      it "returns JSON with POIs" do
        get pois_route_path(route), params: bounds

        expect(response).to have_http_status(:success)
        expect(response.content_type).to include("application/json")

        json = JSON.parse(response.body)
        expect(json["pois"].length).to eq(2)
        expect(json["pois"].first["name"]).to eq("Test Castle")
      end

      it "calls PoiService with the provided bounds" do
        expect(poi_service).to receive(:fetch_pois).with(bounds)

        get pois_route_path(route), params: bounds
      end
    end

    context "when PoiService raises an API error" do
      before do
        allow(poi_service).to receive(:fetch_pois).and_raise(PoiService::ApiError, "Connection failed")
      end

      it "returns an error response" do
        get pois_route_path(route), params: bounds

        expect(response).to have_http_status(:service_unavailable)

        json = JSON.parse(response.body)
        expect(json["error"]).to eq("Connection failed")
      end
    end

    context "with missing bounds parameters" do
      it "returns a bad request error" do
        get pois_route_path(route), params: { south: 51.0 }

        expect(response).to have_http_status(:bad_request)

        json = JSON.parse(response.body)
        expect(json["error"]).to include("bounds")
      end
    end
  end
end
