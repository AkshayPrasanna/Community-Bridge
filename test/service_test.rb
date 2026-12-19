# frozen_string_literal: true

require "test_helper"

# Business behaviour, SPEC §3. Test names carry the acceptance criterion from §7.
class ServiceTest < Minitest::Test
  include SeededDatabase
  include ServiceCalls

  def test_ac1_create_approve_pay_follows_the_balance_table
    assert_includes service("bridge-caseworker").list_participants[:participants],
                    { id: "p_bridge_ana", name: "Ana Rivera" }
    assert_includes service("bridge-caseworker").list_funds[:funds],
                    { id: "f_bridge_general", name: "Emergency Assistance" }
    assert_equal ["0.00", "0.00", "10000.00"], balances

    id = submit

    assert_equal "pending", status_of(id)
    assert_equal ["0.00", "0.00", "10000.00"], balances

    approve(id)

    assert_equal "approved", status_of(id)
    assert_equal ["300.00", "0.00", "9700.00"], balances

    paid = pay(id, reference: "CHK-1001")

    assert_equal ["0.00", "300.00", "9700.00"], balances
    assert_equal(
      { status: "paid", amount: "300.00", created_by: "bridge-caseworker", decided_by: "bridge-manager",
        paid_by: "bridge-finance", payment_reference: "CHK-1001" },
      paid[:request].slice(:status, :amount, :created_by, :decided_by, :paid_by, :payment_reference)
    )
    refute paid[:replayed]
  end

  def test_ac1_summary_totals_cover_the_nonprofits_funds
    approve(submit)

    summary = service("bridge-manager").get_funding_summary

    assert_equal(["Emergency Assistance", "Transportation"], summary[:funds].map { |f| f[:name] })
    assert_equal({ allocation: "10500.00", committed: "300.00", paid: "0.00", available: "10200.00" },
                 summary[:totals])
  end

  def test_ac2_rejecting_changes_no_funding
    id = submit

    result = reject(id)

    assert_equal "rejected", result.dig(:request, :status)
    assert_equal "bridge-manager", result.dig(:request, :decided_by)
    assert_equal ["0.00", "0.00", "10000.00"], balances
  end

  def test_ac3_an_approval_that_does_not_fit_leaves_the_request_pending
    first = submit(fund_id: "f_bridge_transport")
    second = submit(fund_id: "f_bridge_transport")
    approve(first)
    before = snapshot

    error = assert_refused("INSUFFICIENT_FUNDS") { approve(second) }

    assert_includes error.message, "200.00 available"
    assert_equal before, snapshot
    assert_equal "pending", status_of(second)
    assert_equal ["300.00", "0.00", "200.00"], balances("f_bridge_transport")
  end

  def test_ac4_the_whole_fund_can_be_approved_and_not_a_cent_more
    approve(submit(fund_id: "f_bridge_transport", amount: "500.00"))
    one_cent = submit(fund_id: "f_bridge_transport", amount: "0.01")

    assert_refused("INSUFFICIENT_FUNDS") { approve(one_cent) }
    assert_equal ["500.00", "0.00", "0.00"], balances("f_bridge_transport")
  end

  def test_paid_money_stays_unavailable
    first = submit(fund_id: "f_bridge_transport", amount: "500.00")
    approve(first)
    pay(first)

    assert_refused("INSUFFICIENT_FUNDS") { approve(submit(fund_id: "f_bridge_transport", amount: "0.01")) }
    assert_equal ["0.00", "500.00", "0.00"], balances("f_bridge_transport")
  end

  def test_a_request_larger_than_the_fund_can_be_submitted_but_not_approved
    id = submit(fund_id: "f_bridge_transport", amount: "900.00")

    assert_equal "pending", status_of(id)
    assert_refused("INSUFFICIENT_FUNDS") { approve(id) }
  end

  def test_ac7_repeating_a_decision_or_payment_has_no_second_effect
    id = submit
    refute approve(id)[:replayed]

    assert approve(id)[:replayed]
    assert_equal ["300.00", "0.00", "9700.00"], balances

    refute pay(id, reference: "CHK-1001")[:replayed]
    before = snapshot

    assert pay(id, reference: "CHK-1001")[:replayed]
    assert approve(id)[:replayed], "the approval still stands once the request is paid"
    assert_equal before, snapshot
    assert_equal ["0.00", "300.00", "9700.00"], balances
  end

  def test_ac7_repeating_a_rejection_is_a_replay
    id = submit
    reject(id)
    before = snapshot

    assert reject(id)[:replayed]
    assert_equal before, snapshot
  end

  def test_ac8_a_second_reference_or_a_reused_reference_is_a_conflict
    first = submit
    second = submit
    approve(first)
    approve(second)
    pay(first, reference: "CHK-1001")
    before = snapshot

    assert_refused("CONFLICT") { pay(first, reference: "CHK-2002") }
    assert_refused("CONFLICT") { pay(second, reference: "CHK-1001") }
    assert_equal before, snapshot
  end

  def test_ac8_payment_references_are_case_sensitive
    first = submit
    second = submit
    approve(first)
    approve(second)
    pay(first, reference: "CHK-1001")

    assert_refused("CONFLICT") { pay(first, reference: "chk-1001") }
    refute pay(second, reference: "chk-1001")[:replayed]
    assert_equal ["0.00", "600.00", "9400.00"], balances
  end

  def test_ac9_retrying_a_create_returns_the_same_request
    caseworker = service("bridge-caseworker")
    fields = request_fields(idempotency_key: "retry-key-0001")
    first = caseworker.create_request(**fields)

    again = caseworker.create_request(**fields, amount: "300", purpose: "  December rent ")

    refute first[:replayed]
    assert again[:replayed]
    assert_equal first[:request], again[:request]
    assert_equal 1, CommunityBridge::AssistanceRequest.count
  end

  def test_ac9_a_replayed_create_shows_the_request_as_it_is_now
    fields = request_fields
    id = service("bridge-caseworker").create_request(**fields).dig(:request, :id)
    approve(id)

    again = service("bridge-caseworker").create_request(**fields)

    assert_equal [id, "approved", true],
                 [again.dig(:request, :id), again.dig(:request, :status), again[:replayed]]
  end

  def test_ac9_reusing_a_key_for_different_input_is_a_conflict
    caseworker = service("bridge-caseworker")
    fields = request_fields
    caseworker.create_request(**fields)
    before = snapshot

    { amount: "301.00", fund_id: "f_bridge_transport", participant_id: "p_bridge_ben",
      purpose: "Utilities" }.each do |field, value|
      assert_refused("CONFLICT") { caseworker.create_request(**fields, field => value) }
    end
    assert_equal before, snapshot
  end

  def test_an_idempotency_key_belongs_to_one_staff_member
    submit(idempotency_key: "shared-key-01")

    other = service("northside-caseworker").create_request(
      **request_fields(participant_id: "p_north_carla", fund_id: "f_north_housing",
                       idempotency_key: "shared-key-01")
    )

    refute other[:replayed]
    assert_equal 2, CommunityBridge::AssistanceRequest.count
  end

  def test_ac10_transitions_that_are_not_allowed
    pending = submit
    rejected = submit
    approved = submit
    paid = submit
    reject(rejected)
    [approved, paid].each { |id| approve(id) }
    pay(paid)
    before = snapshot

    assert_refused("INVALID_STATE") { pay(pending) }
    assert_refused("INVALID_STATE") { pay(rejected) }
    assert_refused("INVALID_STATE") { approve(rejected) }
    assert_refused("INVALID_STATE") { reject(approved) }
    assert_refused("INVALID_STATE") { reject(paid) }
    assert_equal before, snapshot
  end

  def test_ac14_bad_input_creates_nothing
    bad = [
      { amount: "0" }, { amount: "-5" }, { amount: "10.005" }, { amount: "1,000" }, { amount: "$300" },
      { amount: 300 }, { purpose: "" }, { purpose: " \u00a0 " }, { purpose: "x" * 501 }, { purpose: nil },
      { idempotency_key: "short" }, { idempotency_key: "key-00000001\nmore" },
      { idempotency_key: "has a space" }, { participant_id: "" }, { fund_id: 7 }
    ]

    bad.each do |override|
      assert_refused("VALIDATION_ERROR") { submit(**override) }
    end
    assert_equal 0, CommunityBridge::AssistanceRequest.count
  end

  def test_ac14_a_bad_payment_reference_pays_nothing
    id = submit
    approve(id)

    ["", "CHK 1", "CHK-1\nmore", "x" * 65, nil].each do |reference|
      assert_refused("VALIDATION_ERROR") { pay(id, reference: reference) }
    end
    assert_equal "approved", status_of(id)
  end

  def test_purpose_is_stored_trimmed_and_the_limit_counts_the_text_as_sent
    id = submit(purpose: "  #{'x' * 496}  ")

    stored = service("bridge-manager").get_request(request_id: id).dig(:request, :purpose)

    assert_equal "x" * 496, stored
    assert submit(purpose: "y" * 500)
    assert_refused("VALIDATION_ERROR") { submit(purpose: "  #{'x' * 499}  ") }
  end

  def test_requests_are_listed_oldest_first_and_filtered_by_status
    first = submit
    second = submit
    approve(first)
    finance = service("bridge-finance")

    assert_equal([first, second], finance.list_requests[:requests].map { |r| r[:id] })
    assert_equal([second], finance.list_requests(status: "pending")[:requests].map { |r| r[:id] })
    assert_empty finance.list_requests(status: "paid")[:requests]
    assert_refused("VALIDATION_ERROR") { finance.list_requests(status: "cancelled") }
  end

  def test_fund_counters_match_the_requests
    ids = Array.new(5) { submit(amount: "100.10") }
    ids.first(4).each { |id| approve(id) }
    reject(ids.last)
    ids.first(2).each { |id| pay(id) }

    CommunityBridge::Fund.find_each do |fund|
      requests = CommunityBridge::AssistanceRequest.where(fund_id: fund.id)

      assert_equal requests.where(status: "approved").sum(:amount_cents), fund.committed_cents, fund.id
      assert_equal requests.where(status: "paid").sum(:amount_cents), fund.paid_cents, fund.id
    end
    assert_equal ["200.20", "200.20", "9599.60"], balances
  end

  # A trigger makes the second half of each write fail, after the fund has already changed.
  def test_br8_a_write_that_fails_halfway_leaves_the_fund_as_it_was
    pending = submit
    approved = submit
    approve(approved)
    before = snapshot
    ActiveRecord::Base.lease_connection.execute(<<~SQL)
      CREATE TRIGGER fail_status_change BEFORE UPDATE OF status ON assistance_requests
      BEGIN SELECT RAISE(ABORT, 'status change failed'); END
    SQL

    assert_raises(ActiveRecord::StatementInvalid) { approve(pending) }
    assert_raises(ActiveRecord::StatementInvalid) { pay(approved) }
    assert_equal before, snapshot
  end

  # ActiveRecord is what turns a transaction into BEGIN IMMEDIATE. This fails if that ever changes.
  def test_every_write_takes_the_write_lock_before_reading_the_records
    first = submit
    second = submit
    writes = { create: -> { submit }, approve: -> { approve(first) }, pay: -> { pay(first) },
               reject: -> { reject(second) } }

    writes.each do |name, write|
      statements = sql_from(&write)
      lock_taken = statements.index("BEGIN immediate TRANSACTION")

      assert lock_taken, "#{name} did not take the write lock"
      assert statements.first(lock_taken).all? { |sql| sql.include?('"staff_members"') },
             "#{name} read records before taking the lock"
    end
  end

  def test_a_write_lock_held_elsewhere_gives_busy_and_changes_nothing
    id = submit
    before = snapshot
    ActiveRecord::Base.lease_connection.raw_connection.busy_handler_timeout = 50
    other = SQLite3::Database.new(@db_path)
    other.execute("BEGIN IMMEDIATE")

    assert_refused("BUSY") { approve(id) }

    other.execute("ROLLBACK")
    other.close
    assert_equal before, snapshot
    refute approve(id)[:replayed], "safe to retry once the lock is free"
  end
end
