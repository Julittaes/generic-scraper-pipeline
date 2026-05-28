# frozen_string_literal: true

class ScrapedPage < ApplicationRecord
  enum :parse_status, {
    pending: "pending",
    parsed: "parsed",
    failed: "failed",
    skipped: "skipped"
  }, prefix: true

  validates :url, :s3_key, :fetched_at, presence: true
end
