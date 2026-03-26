# frozen_string_literal: true

class ImageUploader < Shrine
  Attacher.validate do
    validate_mime_type %w[image/jpeg image/png image/gif image/webp]
    validate_max_size 10 * 1024 * 1024 # 10 MB
  end
end
