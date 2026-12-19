# frozen_string_literal: true

require "test_helper"
require "support/mcp_session"

# BR-4 and BR-7 when calls compete, using real MCP server processes over stdio on one database, the way
# each client launches its own server.
class ConcurrencyTest < Minitest::Test
  include SeededDatabase
  include ServiceCalls

  HOLD_SECONDS = 0.5 # well inside the 5 second lock wait

  def test_ac5_competing_approvals_cannot_overspend_a_fund
    ids = Array.new(10) { submit(fund_id: "f_bridge_transport", amount: "100.00") }

    outcomes = approve_at_once(ids)

    assert_equal ["500.00", "0.00", "0.00"], balances("f_bridge_transport")
    assert_equal({ "INSUFFICIENT_FUNDS" => 5, "done" => 5 }, outcomes)
    assert_equal({ "approved" => 5, "pending" => 5 }, statuses)
  end

  def test_ac5_fifteen_requests_of_one_hundred_against_one_thousand
    CommunityBridge::Fund.create!(id: "f_thousand", nonprofit_id: "np_bridge", name: "Thousand",
                                  allocation_cents: 100_000)
    ids = Array.new(15) { submit(fund_id: "f_thousand", amount: "100.00") }

    outcomes = approve_at_once(ids)

    assert_equal ["1000.00", "0.00", "0.00"], balances("f_thousand")
    assert_equal({ "INSUFFICIENT_FUNDS" => 5, "done" => 10 }, outcomes)
  end

  def test_ac6_one_request_approved_by_eight_servers_is_reserved_once
    id = submit

    outcomes = approve_at_once([id] * 8)

    assert_equal ["300.00", "0.00", "9700.00"], balances
    assert_equal({ "done" => 1, "replayed" => 7 }, outcomes)
  end

  def test_ac9_one_create_sent_ten_times_at_once_makes_one_request
    arguments = request_fields(idempotency_key: "same-key-0001")

    outcomes = at_once("bridge-caseworker", [["create_request", arguments]] * 10)

    assert_equal({ "done" => 1, "replayed" => 9 }, outcomes)
    assert_equal 1, CommunityBridge::AssistanceRequest.count
  end

  def test_ac7_one_payment_sent_ten_times_at_once_pays_once
    id = submit
    approve(id)

    outcomes = pay_at_once(id, ["CHK-1001"] * 10)

    assert_equal({ "done" => 1, "replayed" => 9 }, outcomes)
    assert_equal ["0.00", "300.00", "9700.00"], balances
  end

  def test_ac8_ten_payment_references_at_once_pay_once
    id = submit
    approve(id)

    outcomes = pay_at_once(id, (1..10).map { |n| "CHK-#{n}" })

    assert_equal({ "CONFLICT" => 9, "done" => 1 }, outcomes)
    assert_equal ["0.00", "300.00", "9700.00"], balances
  end

  private

  def approve_at_once(ids)
    at_once("bridge-manager", ids.map { |id| ["approve_request", { request_id: id }] })
  end

  def pay_at_once(id, references)
    at_once("bridge-finance",
            references.map { |ref| ["record_payment", { request_id: id, payment_reference: ref }] })
  end

  def statuses
    CommunityBridge::AssistanceRequest.group(:status).count
  end

  # One server per call. All calls are sent while this process holds the database write lock, so every
  # one is in flight when it comes off. Returns how many ended each way.
  def at_once(identity, calls)
    servers = calls.map { Thread.new { McpSession.new(identity, @db_path) } }.map(&:value)
    send_while_locked(servers, calls)
    servers.map { |server| outcome(server.read_reply.fetch("result")) }.tally.sort.to_h
  ensure
    servers&.each(&:close)
  end

  def send_while_locked(servers, calls)
    lock = SQLite3::Database.new(@db_path)
    lock.execute("BEGIN IMMEDIATE")
    servers.zip(calls) do |server, (name, arguments)|
      server.send_request("tools/call", name: name, arguments: arguments)
    end
    sleep HOLD_SECONDS
    # Without this the test could pass just because the servers took turns.
    assert servers.all?(&:waiting?), "a call finished while the database was locked"
  ensure
    lock&.execute("ROLLBACK")
    lock&.close
  end

  def outcome(result)
    return JSON.parse(result.dig("content", 0, "text")).fetch("code") if result["isError"]

    result.dig("structuredContent", "replayed") ? "replayed" : "done"
  end
end
