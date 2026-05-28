# frozen_string_literal: true

require "stringio"

class DashboardController < ApplicationController
  def index
@candidates        = Candidate.order(apply_date: :desc, id: :desc).limit(40)
    @total_candidates  = Candidate.count
    @object_backend    = ScraperObjectStore.backend
    @indeed_configured = IndeedConfig.configured?
  end

  def fetch_candidates
    unless IndeedConfig.configured?
      redirect_to root_path, alert: "Set INDEED_API_KEY, INDEED_CTK, and INDEED_COOKIES before fetching."
      return
    end

    FetchIndeedCandidatesJob.perform_later
    redirect_to root_path, notice: "Indeed candidate fetch enqueued."
  end

  def refetch_candidates
    unless IndeedConfig.configured?
      redirect_to root_path, alert: "Set INDEED_API_KEY, INDEED_CTK, and INDEED_COOKIES before fetching."
      return
    end

    FetchIndeedCandidatesJob.perform_later(force: true)
    redirect_to root_path, notice: "Full re-fetch enqueued — all existing Indeed pages cleared, fetching everything from scratch."
  end

  def export_candidates
    buffer = StringIO.new
    CandidatesCsvExportService.call(buffer)
    send_data buffer.string,
              filename: "candidates_#{Time.current.utc.strftime('%Y%m%dT%H%M%SZ')}.csv",
              type: "text/csv; charset=utf-8"
  end

end
