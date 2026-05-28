# frozen_string_literal: true

class ParseScrapedPagesJob < ApplicationJob
  queue_as :default

  def perform
    ScrapedPage.where(parse_status: :pending).find_each do |page|
      parse_one(page)
    end

    FetchIndeedCandidateEmailsJob.perform_later if IndeedConfig.configured?
  end

  private

  def parse_one(page)
    body = ScraperObjectStore.get(page.s3_key)
    parse_indeed_page(page, body)
  rescue StandardError => e
    page.update!(parse_status: :failed, error_message: "#{e.class}: #{e.message}")
    Rails.logger.error("[ParseScrapedPagesJob] page=#{page.id}: #{e.full_message}")
  end

  def parse_indeed_page(page, body)
    parsed  = JSON.parse(body)
    matches = parsed.dig("data", "findRCPMatches", "matchConnection", "matches") || []
    rows    = IndeedCandidateParserService.call(matches)

    if rows.empty?
      page.update!(parse_status: :skipped, error_message: "No candidates extracted")
      return
    end

    CandidateUpsertService.call(rows)
    page.update!(parse_status: :parsed, error_message: nil)
  end

end
