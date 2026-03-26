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
end
