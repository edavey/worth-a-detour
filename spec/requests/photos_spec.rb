# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Photos", type: :request do
  let(:route) { Route.from_gpx(file_fixture("short_route.gpx")).tap(&:save!) }

  # Helper to create a photo bypassing EXIF extraction
  def create_photo(attrs = {})
    defaults = {
      latitude: 51.45,
      longitude: -2.62,
      image: fixture_file_upload("photo_with_gps.jpg", "image/jpeg"),
      route: route
    }
    Photo.create!(defaults.merge(attrs))
  end

  describe "POST /routes/:route_id/photos" do
    context "with a valid image with GPS data" do
      let(:image_file) { fixture_file_upload("photo_with_gps.jpg", "image/jpeg") }

      it "creates a photo and redirects to route page" do
        expect {
          post route_photos_path(route), params: { photo: { image: image_file, title: "My Photo" } }
        }.to change(Photo, :count).by(1)

        expect(response).to redirect_to(route_path(route))
        expect(Photo.last.route).to eq(route)
      end

      it "sets a success flash message" do
        post route_photos_path(route), params: { photo: { image: image_file } }

        expect(flash[:notice]).to be_present
      end
    end

    context "with an image without GPS data" do
      let(:image_file) { fixture_file_upload("photo_without_gps.jpg", "image/jpeg") }

      it "does not create a photo" do
        expect {
          post route_photos_path(route), params: { photo: { image: image_file } }
        }.not_to change(Photo, :count)
      end

      it "re-renders the route show page with an error" do
        post route_photos_path(route), params: { photo: { image: image_file } }

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.body).to include("GPS")
      end
    end

    context "with no file" do
      it "re-renders the route show page with an error" do
        post route_photos_path(route), params: { photo: {} }

        expect(response).to have_http_status(:unprocessable_entity)
      end
    end
  end
end
