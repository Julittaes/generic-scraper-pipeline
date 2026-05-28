# frozen_string_literal: true

# Fetches all candidate matches from the Indeed employer GraphQL API.
# Handles pagination automatically (20 candidates per page).
#
# Usage:
#   matches = IndeedGraphqlFetcherService.call
#   # => Array of raw match hashes from the GraphQL response
#
# Requires IndeedConfig.api_key, IndeedConfig.ctk, IndeedConfig.cookies to be set.
class IndeedGraphqlFetcherService
  GRAPHQL_URL  = "https://apis.indeed.com/graphql?co=US&locale=en-US"
  PAGE_SIZE    = 20

  # Minimal GraphQL query — requests only the fields we need.
  GRAPHQL_QUERY = <<~GQL.freeze
    query FindRCPMatches($input: OrchestrationMatchesInput!) {
      findRCPMatches(input: $input) {
        overallMatchCountWithoutLimit
        matchConnection {
          pageInfo {
            hasNextPage
          }
          matches {
            candidateSubmission {
              id
              data {
                submissionUuid
                created
                candidateIdentity {
                  candidateId
                }
                profile {
                  name { displayName }
                  contact { phoneNumber email }
                }
                resume {
                  ... on CandidatePdfResume {
                    id
                    downloadUrl
                    txtDownloadUrl
                  }
                  ... on CandidateHtmlFile {
                    id
                    downloadUrl
                    body
                  }
                  ... on CandidateTxtFile {
                    id
                    downloadUrl
                    body
                  }
                  ... on CandidateUnrenderableFile {
                    id
                    downloadUrl
                  }
                }
                metadata {
                  data {
                    ... on CandidateEmploymentHistory {
                      jobTitle
                      company
                    }
                  }
                }
                ... on LegacyCandidateSubmission {
                  legacyID
                }
                ... on IndeedApplyCandidateSubmission {
                  legacyID
                }
                ... on EmployerGeneratedCandidateSubmission {
                  legacyID
                }
                ... on HiddenIndeedApplyCandidateSubmission {
                  legacyID
                }
                ... on HiddenEmployerGeneratedCandidateSubmission {
                  legacyID
                }
              }
            }
          }
        }
      }
    }
  GQL

  class << self
    # Yields each page of raw match arrays as they arrive.
    # If no block given, returns a flat array of all matches.
    def call(
      api_key: IndeedConfig.api_key,
      ctk: IndeedConfig.ctk,
      cookies: IndeedConfig.cookies,
      created_after_ms: IndeedConfig.created_after_ms,
      &block
    )
      raise Error, "IndeedConfig not set — check INDEED_API_KEY, INDEED_CTK, INDEED_COOKIES" unless IndeedConfig.configured?

      all_matches = block ? nil : []
      offset      = 0
      total_so_far = 0

      loop do
        raw_body, parsed = fetch_page(offset: offset, api_key: api_key, ctk: ctk, cookies: cookies, created_after_ms: created_after_ms)
        matches  = parsed.dig("data", "findRCPMatches", "matchConnection", "matches") || []
        has_next = parsed.dig("data", "findRCPMatches", "matchConnection", "pageInfo", "hasNextPage")
        total_so_far += matches.size

        Rails.logger.info("[IndeedGraphqlFetcherService] offset=#{offset} fetched=#{matches.size} total_so_far=#{total_so_far} has_next=#{has_next}")

        if block
          block.call(raw_body, offset, matches)
        else
          all_matches.concat(matches)
        end

        break unless has_next && matches.size == PAGE_SIZE

        offset += PAGE_SIZE
        sleep rand(1.5..3.0)
      end

      all_matches
    end

    private

    def fetch_page(offset:, api_key:, ctk:, cookies:, created_after_ms:)
      connection = Faraday.new do |f|
        f.adapter Faraday.default_adapter
      end

      headers = {
        "accept"                            => "*/*",
        "content-type"                      => "application/json",
        "indeed-api-key"                    => api_key,
        "indeed-client-sub-app"             => "talent-organization-modules",
        "indeed-client-sub-app-component"   => "./CandidateListPage",
        "indeed-ctk"                        => ctk,
        "Cookie"                            => cookies,
        "origin"                            => "https://employers.indeed.com",
        "referer"                           => "https://employers.indeed.com/",
        "user-agent"                        => "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/146.0.0.0 Safari/537.36"
      }

      body = build_body(offset: offset, created_after_ms: created_after_ms)

      response = connection.post(GRAPHQL_URL, body.to_json, headers)

      raise Error, "HTTP #{response.status} from Indeed GraphQL" unless response.status == 200

      raw_body = response.body
      parsed   = JSON.parse(raw_body)

      if parsed["errors"].present?
        raise Error, "GraphQL errors: #{parsed['errors'].map { |e| e['message'] }.join('; ')}"
      end

      [ raw_body, parsed ]
    rescue Faraday::Error => e
      raise Error, "Network error: #{e.message}"
    rescue JSON::ParserError => e
      raise Error, "Invalid JSON response: #{e.message}"
    end

    def build_body(offset:, created_after_ms:)
      {
        "operationName" => "FindRCPMatches",
        "variables"     => {
          "input" => {
            "clientSurfaceName"  => "candidate-list-page",
            "defaultStrategyId"  => "U20GF",
            "limit"              => PAGE_SIZE,
            "context"            => {
              "surfaceContext" => [
                { "contextKey" => "HOSTED_JOB_POST_STATUS", "contextPayload" => "ACTIVE" },
                { "contextKey" => "HOSTED_JOB_POST_STATUS", "contextPayload" => "PAUSED" },
                { "contextKey" => "DISPOSITION",            "contextPayload" => "NEW" },
                { "contextKey" => "DISPOSITION",            "contextPayload" => "PENDING" },
                { "contextKey" => "DISPOSITION",            "contextPayload" => "PHONE_SCREENED" },
                { "contextKey" => "DISPOSITION",            "contextPayload" => "INTERVIEWED" },
                { "contextKey" => "DISPOSITION",            "contextPayload" => "OFFER_MADE" },
                { "contextKey" => "DISPOSITION",            "contextPayload" => "REVIEWED" },
                { "contextKey" => "CREATEDAFTER",           "contextPayload" => created_after_ms.to_s },
                { "contextKey" => "SORT_BY",                "contextPayload" => "APPLY_DATE" },
                { "contextKey" => "SORT_ORDER",             "contextPayload" => "DESCENDING" }
              ]
            },
            "identifiers" => { "jobIdentifiers" => {} },
            "offset"      => offset
          }
        },
        "query"         => GRAPHQL_QUERY
      }
    end
  end

  class Error < StandardError; end
end
