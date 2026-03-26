# frozen_string_literal: true

require "rails_helper"

RSpec.describe Photo, type: :model do
  # Helper to build a photo with default attributes
  def build_photo(attrs = {})
    defaults = {
      latitude: 51.45,
      longitude: -2.62,
      image: File.open(file_fixture("photo_with_gps.jpg"))
    }
    Photo.new(defaults.merge(attrs))
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:image_data) }
    it { is_expected.to validate_presence_of(:latitude) }
    it { is_expected.to validate_presence_of(:longitude) }

    it "validates latitude is between -90 and 90" do
      photo = build_photo(latitude: 91)
      expect(photo).not_to be_valid
      expect(photo.errors[:latitude]).to include("must be between -90 and 90")
    end

    it "validates longitude is between -180 and 180" do
      photo = build_photo(longitude: 181)
      expect(photo).not_to be_valid
      expect(photo.errors[:longitude]).to include("must be between -180 and 180")
    end
  end

  describe "associations" do
    it { is_expected.to belong_to(:route).optional }
  end

  describe ".from_upload" do
    context "with an image containing GPS EXIF data" do
      let(:image_file) { file_fixture("photo_with_gps.jpg") }
      let(:photo) { described_class.from_upload(File.open(image_file)) }

      it "returns a Photo instance" do
        expect(photo).to be_a(Photo)
      end

      it "extracts latitude from EXIF" do
        # Photo has GPS coordinates 51.45 N, 2.62 W
        expect(photo.latitude).to be_within(0.01).of(51.45)
      end

      it "extracts longitude from EXIF" do
        # Longitude is 2.62 W, which should be -2.62
        expect(photo.longitude).to be_within(0.01).of(-2.62)
      end

      it "attaches the image" do
        expect(photo.image).to be_present
      end
    end

    context "with an image without GPS EXIF data" do
      let(:image_file) { file_fixture("photo_without_gps.jpg") }

      it "raises a MissingGpsDataError" do
        expect {
          described_class.from_upload(File.open(image_file))
        }.to raise_error(Photo::MissingGpsDataError)
      end
    end
  end

  describe "#coordinates" do
    let(:photo) { build_photo }

    it "returns [lat, lon] for Leaflet" do
      expect(photo.coordinates).to eq([ 51.45, -2.62 ])
    end
  end

  describe "image derivatives" do
    let(:photo) { build_photo }

    before { photo.save! }

    it "generates a thumbnail derivative" do
      expect(photo.image_derivatives[:thumbnail]).to be_present
    end

    it "generates a large derivative" do
      expect(photo.image_derivatives[:large]).to be_present
    end

    describe "#thumbnail_url" do
      it "returns the URL to the thumbnail" do
        expect(photo.thumbnail_url).to be_present
        expect(photo.thumbnail_url).to start_with("/uploads/")
      end
    end

    describe "#large_url" do
      it "returns the URL to the large version" do
        expect(photo.large_url).to be_present
        expect(photo.large_url).to start_with("/uploads/")
      end
    end
  end
end
