# frozen_string_literal: true

module CommunityBridge
  # The nine tools of SPEC §5. Each tool's name is also the Service method that does the work.
  module Tools
    READ = { read_only_hint: true, destructive_hint: false,
             idempotent_hint: true, open_world_hint: false }.freeze
    ADD = READ.merge(read_only_hint: false).freeze
    CHANGE = ADD.merge(destructive_hint: true).freeze # cannot be undone

    def self.define(description, annotations, output:, input: {}, optional: [])
      { description: description, annotations: annotations,
        input: Schemas.object(input, optional: optional), output: Schemas.object(output) }
    end
    private_class_method :define

    ALL = {
      list_participants: define("List participants in your nonprofit.", READ,
                                output: { participants: Schemas.list(Schemas::NAMED) }),
      list_funds: define("List funding sources in your nonprofit.", READ,
                         output: { funds: Schemas.list(Schemas::NAMED) }),
      create_request: define(
        "Submit an assistance request for an existing participant. It starts as pending and reserves " \
        "no money. When retrying, send the same idempotency_key; a new key creates a new request.",
        ADD,
        input: { participant_id: Schemas::ID, fund_id: Schemas::ID, amount: Schemas::AMOUNT,
                 purpose: Schemas::PURPOSE, idempotency_key: Schemas::IDEMPOTENCY_KEY },
        output: Schemas::WRITE_RESULT[:properties]
      ),
      get_request: define("Get one request and its current status.", READ,
                          input: { request_id: Schemas::ID }, output: { request: Schemas::REQUEST }),
      list_requests: define("List requests, optionally by status.", READ,
                            input: { status: Schemas::STATUS }, optional: [:status],
                            output: { requests: Schemas.list(Schemas::REQUEST) }),
      approve_request: define("Approve a pending request, reserving its full amount against its fund.",
                              CHANGE, input: { request_id: Schemas::ID },
                                      output: Schemas::WRITE_RESULT[:properties]),
      reject_request: define("Reject a pending request. Funding is unchanged.", CHANGE,
                             input: { request_id: Schemas::ID },
                             output: Schemas::WRITE_RESULT[:properties]),
      record_payment: define(
        "Record a simulated payment of the full approved amount. No real money moves.", CHANGE,
        input: { request_id: Schemas::ID, payment_reference: Schemas::PAYMENT_REFERENCE },
        output: Schemas::WRITE_RESULT[:properties]
      ),
      get_funding_summary: define(
        "Allocation, committed, paid and available for each fund, with totals.", READ,
        input: { fund_id: Schemas::ID }, optional: [:fund_id],
        output: { funds: Schemas.list(Schemas::FUND_BALANCE), totals: Schemas.object(Schemas::BALANCE) }
      )
    }.freeze
  end
end
