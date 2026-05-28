# frozen_string_literal: true

# Extracts a real email address from a candidate's resume.
# Checks resume_body first (no HTTP call), then downloads resume_txt_url.
class ResumeEmailExtractorService
  EMAIL_REGEX = /\b[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}\b/

  class << self
    def call(resume_body: nil, resume_txt_url: nil,
             api_key: IndeedConfig.api_key, ctk: IndeedConfig.ctk, cookies: IndeedConfig.cookies)
      email = scan(to_plain_text(resume_body))
      return email if email.present?

      if resume_txt_url.present?
        text  = download(resume_txt_url, api_key: api_key, ctk: ctk, cookies: cookies)
        email = scan(text)
      end

      email
    end

    private

    def scan(text)
      text.to_s.scan(EMAIL_REGEX).first
    end

    def to_plain_text(html)
      html.to_s.gsub(/<[^>]+>/, " ").squish
    end

    def download(url, api_key:, ctk:, cookies:)
      conn = Faraday.new { |f| f.adapter Faraday.default_adapter }
      headers = {
        "Cookie"         => cookies,
        "indeed-api-key" => api_key,
        "indeed-ctk"     => ctk,
        "origin"         => "https://employers.indeed.com",
        "referer"        => "https://employers.indeed.com/",
        "user-agent"     => "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/146.0.0.0 Safari/537.36"
      }.compact
      response = conn.get(url, nil, headers)
      return nil unless response.status == 200

      response.body
    rescue Faraday::Error => e
      Rails.logger.warn("[ResumeEmailExtractorService] Failed to fetch #{url}: #{e.message}")
      nil
    end
  end
end
