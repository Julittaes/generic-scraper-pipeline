# frozen_string_literal: true

# Fetches aliasedEmail for a batch of candidates using the CRP_SignatureFeature
# GraphQL query (the same one the employer candidate review page uses).
#
# Usage:
#   results = IndeedCandidateEmailFetcherService.call(legacy_ids: ["c40f62b3538e", ...])
#   # => { "c40f62b3538e" => "candidate@example.com", ... }
class IndeedCandidateEmailFetcherService
  GRAPHQL_URL = "https://apis.indeed.com/graphql?co=US&locale=en-US"
  BATCH_SIZE  = 50

  GRAPHQL_QUERY = <<~GQL.freeze
    query CRP_SignatureFeature($input: CandidateSubmissionsInput!, $includeConversationAlias: Boolean! = false) {
      candidateSubmissions(input: $input) {
        results {
          id
          ... on CandidateSubmission {
            data {
              submissionUuid
              job {
                node {
                  jobData {
                    title
                  }
                }
              }
              profile {
                contact {
                  aliasedEmail
                  conversationRelay(input: {conversationContext: HQM_DRADIS}) @include(if: $includeConversationAlias) {
                    emailRelay {
                      email
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  GQL

  class << self
    # Returns Hash of { legacy_id => email }
    def call(legacy_ids:, api_key: IndeedConfig.api_key, ctk: IndeedConfig.ctk, cookies: IndeedConfig.cookies)
      results = {}

      legacy_ids.each_slice(BATCH_SIZE) do |batch|
        fetch_batch(batch, api_key: api_key, ctk: ctk, cookies: cookies).each do |result|
          data      = result.dig("data") || {}
          uuid      = data.dig("submissionUuid").presence
          email     = data.dig("profile", "contact", "aliasedEmail").presence ||
                      data.dig("profile", "contact", "conversationRelay", "emailRelay", "email").presence
          job_title = data.dig("job", "node", "jobData", "title").presence
          next unless uuid && email

          results[uuid] = { "email" => email, "job_title" => job_title }
        end
      end

      results
    end

    private

    def fetch_batch(legacy_ids, api_key:, ctk:, cookies:)
      connection = Faraday.new do |f|
        f.adapter Faraday.default_adapter
      end

      headers = {
        "accept"                            => "*/*",
        "content-type"                      => "application/json",
        "indeed-api-key"                    => api_key,
        "indeed-client-sub-app"             => "talent-management-experience",
        "indeed-client-sub-app-component"   => "./CandidateReviewPage",
        "indeed-ctk"                        => ctk,
        "Cookie"                            => cookies,
        "origin"                            => "https://employers.indeed.com",
        "referer"                           => "https://employers.indeed.com/",
        "user-agent"                        => "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/146.0.0.0 Safari/537.36"
      }

      body = {
        "operationName" => "CRP_SignatureFeature",
        "variables"     => {
          "includeConversationAlias" => true,
          "input"                    => { "legacyIds" => legacy_ids }
        },
        "query" => GRAPHQL_QUERY
      }

      response = connection.post(GRAPHQL_URL, body.to_json, headers)
      raise Error, "HTTP #{response.status} from Indeed email query" unless response.status == 200

      parsed = JSON.parse(response.body)
      Array(parsed.dig("data", "candidateSubmissions", "results"))
    rescue Faraday::Error => e
      raise Error, "Network error: #{e.message}"
    rescue JSON::ParserError => e
      raise Error, "Invalid JSON: #{e.message}"
    end
  end

  class Error < StandardError; end
end
