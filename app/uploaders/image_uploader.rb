# frozen_string_literal: true

class ImageUploader < Shrine
  include ImageProcessing::MiniMagick

  Attacher.validate do
    validate_mime_type %w[image/jpeg image/png image/gif image/webp]
    validate_max_size 10 * 1024 * 1024 # 10 MB
  end

  Attacher.derivatives do |original|
    magick = ImageProcessing::MiniMagick.source(original)

    {
      thumbnail: magick.resize_to_limit!(200, 200),
      large: magick.resize_to_limit!(1600, 1600)
    }
  end
end
