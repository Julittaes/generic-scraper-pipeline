# frozen_string_literal: true

# Persists raw response bytes under a stable key.
#
# Backend priority (first configured wins):
#   1. GCS  — set GOOGLE_GCS_BUCKET + GOOGLE_APPLICATION_CREDENTIALS
#   2. S3   — set SCRAPER_S3_BUCKET + AWS credentials
#   3. Local disk — default, writes to storage/scraped_objects/
class ScraperObjectStore
  class Error < StandardError; end

  class << self
    def put(body, content_type: "application/octet-stream")
      bytes = body.is_a?(String) ? body.b : body.to_s.b

      if ScraperConfig.use_gcs?
        key = path_key
        gcs_client.put(bytes, key: key, content_type: content_type)
        [ key, bytes.bytesize ]
      elsif ScraperConfig.use_s3?
        key = path_key
        s3_client.put_object(bucket: ScraperConfig.s3_bucket, key: key, body: bytes, content_type: content_type)
        [ key, bytes.bytesize ]
      else
        key = path_key
        path = local_path_for(key)
        path.dirname.mkpath
        path.binwrite(bytes)
        [ key, bytes.bytesize ]
      end
    end

    def get(key)
      if ScraperConfig.use_gcs?
        gcs_client.get(key)
      elsif ScraperConfig.use_s3?
        resp = s3_client.get_object(bucket: ScraperConfig.s3_bucket, key: key)
        resp.body.read
      else
        path = local_path_for(key)
        raise Error, "Missing object #{key}" unless path.file?

        path.binread
      end
    end

    def backend
      if ScraperConfig.use_gcs?
        :gcs
      elsif ScraperConfig.use_s3?
        :s3
      else
        :disk
      end
    end

    private

    def path_key
      "scraped_pages/#{Time.current.utc.strftime('%Y/%m/%d')}/#{SecureRandom.uuid}"
    end

    def local_path_for(key)
      Rails.root.join("storage", "scraped_objects", key)
    end

    def gcs_client
      @gcs_client ||= GcsClient.new
    end

    def s3_client
      @s3_client ||= Aws::S3::Client.new(
        region:            ENV.fetch("AWS_REGION", "us-east-1"),
        access_key_id:     ENV.fetch("AWS_ACCESS_KEY_ID"),
        secret_access_key: ENV.fetch("AWS_SECRET_ACCESS_KEY")
      )
    end
  end
end
