# frozen_string_literal: true

module CommunityBridge
  # JSON Schema pieces for the tool inputs and outputs of SPEC §5.
  module Schemas
    def self.object(properties, optional: [])
      { type: "object", properties: properties, required: (properties.keys - optional).map(&:to_s),
        additionalProperties: false }
    end

    def self.list(items)
      { type: "array", items: items }
    end

    TEXT = { type: "string" }.freeze
    BOOLEAN = { type: "boolean" }.freeze
    ID = { type: "string", minLength: 1, maxLength: Input::MAX_ID }.freeze
    STATUS = { type: "string", enum: Input::STATUSES }.freeze
    MONEY = { type: "string", pattern: '^\d+\.\d{2}$' }.freeze
    TIME = { type: "string", format: "date-time" }.freeze
    OPTIONAL_TEXT = { type: %w[string null] }.freeze
    OPTIONAL_TIME = { type: %w[string null], format: "date-time" }.freeze

    AMOUNT = { type: "string", pattern: '^(0|[1-9]\d{0,6})(\.\d{1,2})?$',
               description: 'US dollars as text, such as "300.00". More than 0.' }.freeze
    PURPOSE = { type: "string", minLength: 1, maxLength: Input::MAX_PURPOSE,
                description: "What the money is for." }.freeze
    IDEMPOTENCY_KEY = { type: "string", pattern: "^[A-Za-z0-9._:-]{8,100}$",
                        description: "A unique value you choose. Send the same one when retrying." }.freeze
    PAYMENT_REFERENCE = { type: "string", pattern: "^[A-Za-z0-9._/-]{1,64}$",
                          description: "Your reference for this payment, such as a cheque number. " \
                                       "Send the same one when retrying." }.freeze

    NAMED = object({ id: ID, name: TEXT })
    REQUEST = object({ id: ID, participant_id: ID, fund_id: ID, amount: MONEY, purpose: TEXT,
                       status: STATUS, created_by: ID, created_at: TIME,
                       decided_by: OPTIONAL_TEXT, decided_at: OPTIONAL_TIME,
                       paid_by: OPTIONAL_TEXT, paid_at: OPTIONAL_TIME, payment_reference: OPTIONAL_TEXT })
    BALANCE = { allocation: MONEY, committed: MONEY, paid: MONEY, available: MONEY }.freeze
    FUND_BALANCE = object({ fund_id: ID, name: TEXT, **BALANCE })
    WRITE_RESULT = object({ request: REQUEST, replayed: BOOLEAN })
  end
end
