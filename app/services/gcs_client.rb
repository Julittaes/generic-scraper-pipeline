# frozen_string_literal: true

require "google/cloud/storage"

# Thin wrapper around Google Cloud Storage for storing and retrieving
# raw scraped blobs. Authenticates via GOOGLE_APPLICATION_CREDENTIALS.
class GcsClient
  class Error < StandardError; end

  def put(body, key:, content_type: "application/json")
    bucket.create_file(StringIO.new(body), key, content_type: content_type)
  rescue Google::Cloud::Error => e
    raise Error, "GCS upload failed: #{e.message}"
  end

  def get(key)
    file = bucket.file(key)
    raise Error, "Missing object #{key}" unless file

    file.download.read
  rescue Google::Cloud::Error => e
    raise Error, "GCS download failed (#{key}): #{e.message}"
  end

  private

  def bucket
    @bucket ||= storage.bucket(ScraperConfig.gcs_bucket, skip_lookup: true)
  end

  def storage
    @storage ||= if (json = ENV["GOOGLE_SERVICE_ACCOUNT_JSON"].presence)
      Google::Cloud::Storage.new(credentials: JSON.parse(json))
    else
      Google::Cloud::Storage.new(
        credentials: Rails.root.join(ENV.fetch("GOOGLE_APPLICATION_CREDENTIALS"))
      )
    end
  end
end
