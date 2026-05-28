# frozen_string_literal: true

class Api::CandidatesController < Api::BaseController
  def index
    limit  = params[:limit].present? ? [[params[:limit].to_i, 1].max, 1000].min : 100
    offset = params[:offset].to_i.clamp(0, Float::INFINITY)

    candidates = Candidate.order(apply_date: :desc, id: :desc)
                          .limit(limit)
                          .offset(offset)

    render json: {
      total:      Candidate.count,
      limit:      limit,
      offset:     offset,
      candidates: candidates.map { |c| serialize(c) }
    }
  end

  private

  def serialize(c)
    {
      external_id:  c.external_id,
      display_name: c.display_name,
      phone:        c.phone,
      email:        c.email,
      job_title:    c.job_title,
      company:      c.company,
      apply_date:   c.apply_date&.iso8601,
      resume_url:   c.resume_url
    }
  end
end
