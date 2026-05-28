# frozen_string_literal: true

module ScraperConfig
  module_function

  def s3_bucket
    ENV["SCRAPER_S3_BUCKET"].presence || ENV["AWS_S3_BUCKET"].presence
  end

  def use_s3?
    s3_bucket.present? && ENV["AWS_ACCESS_KEY_ID"].present? && ENV["AWS_SECRET_ACCESS_KEY"].present?
  end

  def gcs_bucket
    ENV["GOOGLE_GCS_BUCKET"].presence
  end

  def use_gcs?
    gcs_bucket.present? && (ENV["GOOGLE_APPLICATION_CREDENTIALS"].present? || ENV["GOOGLE_SERVICE_ACCOUNT_JSON"].present?)
  end
end
