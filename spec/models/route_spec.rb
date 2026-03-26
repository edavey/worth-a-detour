# frozen_string_literal: true

require "rails_helper"

RSpec.describe Route, type: :model do
  describe "validations" do
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_presence_of(:geometry) }
    it { is_expected.to validate_presence_of(:gpx_data) }
  end

  describe ".from_gpx" do
    context "with a valid GPX file" do
      let(:gpx_file) { file_fixture("short_route.gpx") }
      let(:route) { described_class.from_gpx(gpx_file) }

      it "returns a Route instance" do
        expect(route).to be_a(Route)
      end

      it "extracts the name from GPX" do
        expect(route.name).to eq("Severn Beach to Gloucester (via St Briavels and the \"Golden Triangle\")")
      end

      it "stores the original GPX data" do
        expect(route.gpx_data).to include("<gpx")
        expect(route.gpx_data).to include("<trkpt")
      end

      it "creates a geometry from trackpoints" do
        expect(route.geometry).to be_present
        expect(route.geometry.geometry_type).to eq(RGeo::Feature::LineString)
      end

      it "preserves all trackpoints in the geometry" do
        expect(route.geometry.num_points).to eq(1047)
      end

      it "calculates distance in km" do
        expect(route.distance_in_km).to be_a(Integer)
        expect(route.distance_in_km).to be > 0
      end
    end

    context "with a GPX file with elevation data" do
      let(:gpx_file) { file_fixture("route_with_elevation.gpx") }
      let(:route) { described_class.from_gpx(gpx_file) }

      it "calculates total ascent in meters" do
        # Elevation profile: 100 -> 150 (+50) -> 120 (-30) -> 200 (+80)
        # Total ascent = 50 + 80 = 130
        expect(route.elevation_in_meters).to eq(130)
      end
    end

    context "with a GPX file with no name element" do
      let(:gpx_file) { file_fixture("no_name_route.gpx") }
      let(:route) { described_class.from_gpx(gpx_file) }

      it "falls back to filename" do
        expect(route.name).to eq("no_name_route")
      end
    end

    context "with a GPX file with description" do
      let(:gpx_file) { file_fixture("route_with_description.gpx") }
      let(:route) { described_class.from_gpx(gpx_file) }

      it "extracts the description" do
        expect(route.description).to eq("A lovely ride through the countryside")
      end
    end

    context "with an invalid file" do
      let(:invalid_file) { file_fixture("invalid.txt") }

      it "raises an error" do
        expect { described_class.from_gpx(invalid_file) }.to raise_error(Route::InvalidGpxError)
      end
    end
  end

  describe "#coordinates" do
    let(:gpx_file) { file_fixture("short_route.gpx") }
    let(:route) { described_class.from_gpx(gpx_file) }

    it "returns an array of [lat, lon] pairs" do
      coords = route.coordinates

      expect(coords).to be_an(Array)
      expect(coords.first).to eq([ 51.56019, -2.66436 ])
      expect(coords.length).to eq(1047)
    end
  end

  describe "#bounds" do
    let(:gpx_file) { file_fixture("short_route.gpx") }
    let(:route) { described_class.from_gpx(gpx_file) }

    it "returns [[south, west], [north, east]] for Leaflet fitBounds" do
      bounds = route.bounds

      expect(bounds).to be_an(Array)
      expect(bounds.length).to eq(2)

      south_west, north_east = bounds
      expect(south_west[0]).to be < north_east[0] # south < north
      expect(south_west[1]).to be < north_east[1] # west < east
    end
  end
end
