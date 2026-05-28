# frozen_string_literal: true

# Configuration for Indeed employer candidate scraping.
# Set these ENV vars before running FetchIndeedCandidatesJob:
#
#   INDEED_API_KEY          — value of the `indeed-api-key` request header
#   INDEED_CTK              — value of the `indeed-ctk` header (matches CTK cookie)
#   INDEED_COOKIES          — full Cookie header string from a logged-in browser session
#   INDEED_CREATED_AFTER_MS — Unix ms timestamp; only candidates after this date are
#                             returned (default: 1 year ago)
module IndeedConfig
  module_function

  def api_key
    ENV.fetch("INDEED_API_KEY", "")
  end

  def ctk
    ENV.fetch("INDEED_CTK", "")
  end

  def cookies
    ENV.fetch("INDEED_COOKIES", "")
  end

  # Millisecond timestamp used as the CREATEDAFTER filter in the GraphQL context.
  def created_after_ms
    ENV["INDEED_CREATED_AFTER_MS"].presence&.to_i || (1.year.ago.to_i * 1000)
  end

  def configured?
    api_key.present? && ctk.present? && cookies.present?
  end
end
