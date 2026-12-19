# frozen_string_literal: true

module CommunityBridge
  # The nine actions, one method per tool (reads are in Queries). Every method checks input, then role,
  # then looks only inside the caller's nonprofit. Each write is one transaction holding the database
  # write lock (see DB).
  class Service
    include Queries

    def initialize(actor)
      @actor = actor
    end

    def create_request(participant_id:, fund_id:, amount:, purpose:, idempotency_key:)
      fields = {
        participant_id: Input.id!(participant_id, "participant_id"),
        fund_id: Input.id!(fund_id, "fund_id"),
        amount_cents: Money.parse(amount),
        purpose: Input.purpose!(purpose)
      }
      Input.idempotency_key!(idempotency_key)
      allow!(:create_request)

      write do
        mine = own(AssistanceRequest).where(created_by_id: @actor.id)
        earlier = mine.find_by(idempotency_key: idempotency_key)
        earlier ? replay_create(earlier, fields) : insert(fields, idempotency_key)
      end
    end

    def approve_request(request_id:)
      Input.id!(request_id, "request_id")
      allow!(:approve_request)

      write do
        request = find(AssistanceRequest, request_id)
        case request.status
        when "pending" then approve(request)
        when "approved", "paid" then result(request, replayed: true)
        else refuse_state!(request, "approve")
        end
      end
    end

    def reject_request(request_id:)
      Input.id!(request_id, "request_id")
      allow!(:reject_request)

      write do
        request = find(AssistanceRequest, request_id)
        case request.status
        when "pending" then decide(request, "rejected")
        when "rejected" then result(request, replayed: true)
        else refuse_state!(request, "reject")
        end
      end
    end

    def record_payment(request_id:, payment_reference:)
      Input.id!(request_id, "request_id")
      Input.payment_reference!(payment_reference)
      allow!(:record_payment)

      write do
        request = find(AssistanceRequest, request_id)
        case request.status
        when "approved" then pay(request, payment_reference)
        when "paid" then replay_payment(request, payment_reference)
        else refuse_state!(request, "record a payment for")
        end
      end
    end

    private

    def allow!(action)
      Policy.allow!(@actor, action)
    end

    def own(model)
      model.where(nonprofit_id: @actor.nonprofit_id)
    end

    # Another nonprofit's id gets exactly the same answer as an id that does not exist.
    def find(model, id)
      own(model).find_by(id: id) ||
        refuse!("NOT_FOUND", "#{model.name.demodulize.underscore.humanize} not found.")
    end

    def write(&)
      ActiveRecord::Base.transaction(&)
    rescue ActiveRecord::StatementTimeout
      refuse!("BUSY", "The database is busy. It is safe to retry.")
    end

    def insert(fields, idempotency_key)
      find(Participant, fields[:participant_id])
      find(Fund, fields[:fund_id])
      created = AssistanceRequest.create!(
        **fields, id: "req_#{SecureRandom.hex(6)}", nonprofit_id: @actor.nonprofit_id,
                  created_by_id: @actor.id, idempotency_key: idempotency_key
      )
      result(created, replayed: false)
    end

    def replay_create(earlier, fields)
      return result(earlier, replayed: true) if fields.all? { |name, value| earlier[name] == value }

      refuse!("CONFLICT", "This idempotency_key was already used for a different request.")
    end

    # Reserves only if the fund can cover it. Otherwise no row changes and the request stays pending.
    def approve(request)
      amount = request.amount_cents
      fund = own(Fund).where(id: request.fund_id)
      reserved = fund.where("allocation_cents - committed_cents - paid_cents >= ?", amount)
                     .update_all(["committed_cents = committed_cents + ?", amount])
      refuse_funds!(fund.first, amount) if reserved.zero?

      decide(request, "approved")
    end

    def decide(request, status)
      move(request, from: "pending", status: status, decided_by_id: @actor.id, decided_at: Time.now.utc)
    end

    def pay(request, reference)
      if own(AssistanceRequest).exists?(payment_reference: reference)
        refuse!("CONFLICT", "This payment_reference is already used by another request.")
      end

      amount = request.amount_cents
      own(Fund).where(id: request.fund_id).update_all(
        ["committed_cents = committed_cents - ?, paid_cents = paid_cents + ?", amount, amount]
      )
      move(request, from: "approved", status: "paid", paid_by_id: @actor.id, paid_at: Time.now.utc,
                    payment_reference: reference)
    end

    def replay_payment(request, reference)
      return result(request, replayed: true) if request.payment_reference == reference

      refuse!("CONFLICT", "This request is already paid under a different payment_reference.")
    end

    # Changes the status only if it is still what was read. The write lock already ensures that; if it
    # ever did not, raising here rolls back the fund change too.
    def move(request, from:, **changes)
      moved = own(AssistanceRequest).where(id: request.id, status: from).update_all(changes)
      raise "Request #{request.id} was no longer #{from}" unless moved == 1

      result(request.reload, replayed: false)
    end

    def result(record, replayed:)
      { request: Present.request(record), replayed: replayed }
    end

    def refuse_state!(request, verb)
      refuse!("INVALID_STATE", "Cannot #{verb} a #{request.status} request.")
    end

    def refuse_funds!(fund, amount)
      refuse!("INSUFFICIENT_FUNDS",
              "The fund has #{Money.format(fund.available_cents)} available; " \
              "this request needs #{Money.format(amount)}.")
    end

    def refuse!(code, message)
      raise Failure.new(code, message)
    end
  end
end
