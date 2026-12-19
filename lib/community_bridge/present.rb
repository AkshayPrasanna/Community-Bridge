# frozen_string_literal: true

module CommunityBridge
  # Turns records into the output shapes of SPEC §5.
  module Present
    def self.request(record)
      {
        id: record.id, participant_id: record.participant_id, fund_id: record.fund_id,
        amount: Money.format(record.amount_cents), purpose: record.purpose, status: record.status,
        created_by: record.created_by_id, created_at: time(record.created_at),
        decided_by: record.decided_by_id, decided_at: time(record.decided_at),
        paid_by: record.paid_by_id, paid_at: time(record.paid_at),
        payment_reference: record.payment_reference
      }
    end

    def self.fund(record)
      { fund_id: record.id, name: record.name }.merge(balance([record]))
    end

    def self.balance(funds)
      cents = {
        allocation: funds.sum(&:allocation_cents),
        committed: funds.sum(&:committed_cents),
        paid: funds.sum(&:paid_cents),
        available: funds.sum(&:available_cents)
      }
      cents.transform_values { |value| Money.format(value) }
    end

    def self.time(value)
      value&.utc&.iso8601
    end
    private_class_method :time
  end
end
