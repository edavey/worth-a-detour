# frozen_string_literal: true

require "rails_helper"

RSpec.describe PoiService do
  let(:bounds) { { south: 51.4, west: -2.7, north: 51.5, east: -2.5 } }
  let(:service) { described_class.new }

  describe "#fetch_pois" do
    let(:overpass_response) do
      {
        "elements" => [
          {
            "type" => "node",
            "id" => 123456,
            "lat" => 51.45,
            "lon" => -2.6,
            "tags" => {
              "name" => "Chepstow Castle",
              "historic" => "castle"
            }
          },
          {
            "type" => "node",
            "id" => 789012,
            "lat" => 51.48,
            "lon" => -2.55,
            "tags" => {
              "name" => "Tintern Abbey",
              "historic" => "monument"
            }
          }
        ]
      }
    end

    before do
      stub_request(:post, "https://overpass-api.de/api/interpreter")
        .to_return(
          status: 200,
          body: overpass_response.to_json,
          headers: { "Content-Type" => "application/json" }
        )
    end

    it "returns an array of POI hashes" do
      pois = service.fetch_pois(bounds)

      expect(pois).to be_an(Array)
      expect(pois.length).to eq(2)
    end

    it "extracts POI attributes correctly" do
      pois = service.fetch_pois(bounds)
      castle = pois.find { |p| p[:name] == "Chepstow Castle" }

      expect(castle).to include(
        id: 123456,
        name: "Chepstow Castle",
        lat: 51.45,
        lon: -2.6,
        category: "castle"
      )
    end

    it "includes OSM URL for each POI" do
      pois = service.fetch_pois(bounds)
      castle = pois.find { |p| p[:name] == "Chepstow Castle" }

      expect(castle[:osm_url]).to eq("https://www.openstreetmap.org/node/123456")
    end

    context "when POIs have no name tag" do
      let(:overpass_response) do
        {
          "elements" => [
            {
              "type" => "node",
              "id" => 8035495496,
              "lat" => 51.7379036,
              "lon" => -2.641795,
              "tags" => {
                "tourism" => "viewpoint"
              }
            },
            {
              "type" => "node",
              "id" => 123456,
              "lat" => 51.45,
              "lon" => -2.6,
              "tags" => {
                "name" => "Chepstow Castle",
                "historic" => "castle"
              }
            }
          ]
        }
      end

      it "includes unnamed POIs with a fallback label" do
        pois = service.fetch_pois(bounds)

        expect(pois.length).to eq(2)
      end

      it "uses 'Unnamed <category>' as the name for unnamed POIs" do
        pois = service.fetch_pois(bounds)
        viewpoint = pois.find { |p| p[:id] == 8035495496 }

        expect(viewpoint[:name]).to eq("Unnamed viewpoint")
      end

      it "still uses the actual name for named POIs" do
        pois = service.fetch_pois(bounds)
        castle = pois.find { |p| p[:id] == 123456 }

        expect(castle[:name]).to eq("Chepstow Castle")
      end
    end

    context "when the same POI appears as multiple OSM elements" do
      let(:overpass_response) do
        {
          "elements" => [
            {
              "type" => "way",
              "id" => 1346485339,
              "center" => { "lat" => 51.7405, "lon" => -2.6455 },
              "tags" => {
                "name" => "St Briavels Castle",
                "historic" => "ruins",
                "ruins" => "castle"
              }
            },
            {
              "type" => "relation",
              "id" => 18468216,
              "center" => { "lat" => 51.7406, "lon" => -2.6454 },
              "tags" => {
                "name" => "St Briavels Castle",
                "tourism" => "hostel",
                "castle_type" => "defensive"
              }
            }
          ]
        }
      end

      it "de-duplicates POIs with the same name within 100m" do
        pois = service.fetch_pois(bounds)

        expect(pois.length).to eq(1)
        expect(pois.first[:name]).to eq("St Briavels Castle")
      end

      it "prefers the element with a historic category over tourism" do
        pois = service.fetch_pois(bounds)

        expect(pois.first[:osm_url]).to include("way/1346485339")
      end
    end

    context "when POIs are mapped as ways or relations" do
      let(:overpass_response) do
        {
          "elements" => [
            {
              "type" => "way",
              "id" => 350627267,
              "center" => { "lat" => 51.644, "lon" => -2.6758 },
              "tags" => {
                "name" => "Chepstow Castle",
                "historic" => "castle"
              }
            },
            {
              "type" => "relation",
              "id" => 12126861,
              "center" => { "lat" => 51.55, "lon" => -2.65 },
              "tags" => {
                "name" => "Old Sea Bank",
                "historic" => "archaeological_site"
              }
            }
          ]
        }
      end

      it "extracts coordinates from center for ways" do
        pois = service.fetch_pois(bounds)
        castle = pois.find { |p| p[:name] == "Chepstow Castle" }

        expect(castle).to include(lat: 51.644, lon: -2.6758)
        expect(castle[:osm_url]).to eq("https://www.openstreetmap.org/way/350627267")
      end

      it "extracts coordinates from center for relations" do
        pois = service.fetch_pois(bounds)
        sea_bank = pois.find { |p| p[:name] == "Old Sea Bank" }

        expect(sea_bank).to include(lat: 51.55, lon: -2.65)
        expect(sea_bank[:osm_url]).to eq("https://www.openstreetmap.org/relation/12126861")
      end
    end

    it "caches results" do
      # Use memory store for this test
      allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)

      service.fetch_pois(bounds)
      service.fetch_pois(bounds)

      expect(WebMock).to have_requested(:post, "https://overpass-api.de/api/interpreter").once
    end

    context "when the API returns a rate limit error" do
      before do
        # 429 should not trigger fallback - all endpoints likely share rate limits
        stub_request(:post, "https://overpass-api.de/api/interpreter")
          .to_return(status: 429, body: "Rate limited")
      end

      it "raises a PoiService::ApiError without trying fallbacks" do
        expect { service.fetch_pois(bounds) }.to raise_error(PoiService::ApiError, /429/)
      end
    end

    context "when the primary endpoint times out" do
      let(:overpass_response) do
        {
          "elements" => [
            {
              "type" => "node",
              "id" => 123456,
              "lat" => 51.45,
              "lon" => -2.6,
              "tags" => {
                "name" => "Chepstow Castle",
                "historic" => "castle"
              }
            }
          ]
        }
      end

      before do
        stub_request(:post, "https://overpass-api.de/api/interpreter")
          .to_timeout

        stub_request(:post, "https://overpass.private.coffee/api/interpreter")
          .to_return(
            status: 200,
            body: overpass_response.to_json,
            headers: { "Content-Type" => "application/json" }
          )
      end

      it "falls back to the secondary endpoint" do
        pois = service.fetch_pois(bounds)

        expect(pois.length).to eq(1)
        expect(pois.first[:name]).to eq("Chepstow Castle")
      end
    end

    context "when the primary endpoint fails but fallback succeeds" do
      let(:overpass_response) do
        {
          "elements" => [
            {
              "type" => "node",
              "id" => 123456,
              "lat" => 51.45,
              "lon" => -2.6,
              "tags" => {
                "name" => "Chepstow Castle",
                "historic" => "castle"
              }
            }
          ]
        }
      end

      before do
        stub_request(:post, "https://overpass-api.de/api/interpreter")
          .to_return(status: 503, body: "Service Unavailable")

        stub_request(:post, "https://overpass.private.coffee/api/interpreter")
          .to_return(
            status: 200,
            body: overpass_response.to_json,
            headers: { "Content-Type" => "application/json" }
          )
      end

      it "falls back to the secondary endpoint" do
        pois = service.fetch_pois(bounds)

        expect(pois.length).to eq(1)
        expect(pois.first[:name]).to eq("Chepstow Castle")
      end

      it "logs the fallback" do
        allow(Rails.logger).to receive(:warn)

        service.fetch_pois(bounds)

        expect(Rails.logger).to have_received(:warn).with(/Falling back/)
      end
    end

    context "when all endpoints fail" do
      before do
        stub_request(:post, "https://overpass-api.de/api/interpreter")
          .to_return(status: 503, body: "Service Unavailable")

        stub_request(:post, "https://overpass.private.coffee/api/interpreter")
          .to_return(status: 503, body: "Service Unavailable")

        stub_request(:post, "https://maps.mail.ru/osm/tools/overpass/api/interpreter")
          .to_return(status: 503, body: "Service Unavailable")
      end

      it "raises a PoiService::ApiError" do
        expect { service.fetch_pois(bounds) }.to raise_error(PoiService::ApiError, /All Overpass API endpoints failed/)
      end
    end
  end

  describe "#build_query" do
    it "includes all POI categories" do
      query = service.send(:build_query, bounds)

      expect(query).to include('"historic"="castle"')
      expect(query).to include('"historic"="ruins"')
      expect(query).to include('"historic"="monument"')
      expect(query).to include('"historic"="archaeological_site"')
      expect(query).to include('"historic"="memorial"')
      expect(query).to include('"historic"="manor"')
      expect(query).to include('"historic"="milestone"')
      expect(query).to include('"tourism"="museum"')
      expect(query).to include('"tourism"="viewpoint"')
      expect(query).to include('"tourism"="artwork"')
    end

    it "queries nodes, ways, and relations" do
      query = service.send(:build_query, bounds)

      # Check that we query all three types for at least one category
      expect(query).to include('node["historic"="castle"]')
      expect(query).to include('way["historic"="castle"]')
      expect(query).to include('relation["historic"="castle"]')
    end

    it "uses 'out center body' to get centroids for ways/relations" do
      query = service.send(:build_query, bounds)

      expect(query).to include("out center body")
    end

    it "includes the bounding box" do
      query = service.send(:build_query, bounds)

      expect(query).to include("51.4,-2.7,51.5,-2.5")
    end
  end

  describe "POI categories" do
    it "defines the expected categories" do
      expect(described_class::CATEGORIES).to contain_exactly(
        { tag: "historic", value: "castle" },
        { tag: "historic", value: "ruins" },
        { tag: "historic", value: "monument" },
        { tag: "historic", value: "archaeological_site" },
        { tag: "historic", value: "memorial" },
        { tag: "historic", value: "manor" },
        { tag: "historic", value: "milestone" },
        { tag: "tourism", value: "museum" },
        { tag: "tourism", value: "viewpoint" },
        { tag: "tourism", value: "artwork" }
      )
    end
  end
end
