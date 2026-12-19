# frozen_string_literal: true

require "test_helper"
require "json"
require "rbconfig"

# BR-4 and BR-7 when approvals compete, using real separate processes and a real database file.
class ConcurrencyTest < Minitest::Test
  include SeededDatabase
  include ServiceCalls

  WORKER = File.join(__dir__, "support", "approval_worker.rb")
  HOLD_SECONDS = 0.5 # well inside the 5 second lock wait

  def test_ac5_competing_approvals_cannot_overspend_a_fund
    ids = Array.new(10) { submit(fund_id: "f_bridge_transport", amount: "100.00") }

    outcomes = approve_at_once(ids)

    assert_equal ["500.00", "0.00", "0.00"], balances("f_bridge_transport")
    assert_equal({ "INSUFFICIENT_FUNDS" => 5, "approved" => 5 }, outcomes.tally.sort.to_h)
    assert_equal({ "approved" => 5, "pending" => 5 },
                 CommunityBridge::AssistanceRequest.group(:status).count)
  end

  def test_ac6_competing_approvals_of_one_request_reserve_it_once
    id = submit

    outcomes = approve_at_once([id] * 8)

    assert_equal ["300.00", "0.00", "9700.00"], balances
    assert_equal({ "approved" => 1, "replayed" => 7 }, outcomes.tally.sort.to_h)
  end

  private

  # One process per id. All approve while this process holds the write lock, so every approval is in
  # flight at once when it is released.
  def approve_at_once(request_ids)
    workers = request_ids.map { |id| start_worker(id) }
    released_at = release_together(workers)
    reports = workers.map { |worker| JSON.parse(worker.read) }

    # Without this the test could pass just because the processes took turns.
    assert reports.all? { |report| report["started"] < released_at }, "approvals did not overlap"
    reports.map { |report| report["outcome"] }
  ensure
    workers&.each(&:close)
  end

  def start_worker(request_id)
    lib = File.join(CommunityBridge::ROOT, "lib")
    IO.popen([RbConfig.ruby, "-I", lib, WORKER, @db_path, "bridge-manager", request_id], "r+")
  end

  # Waits until every process is connected, tells them all to go, and returns when the lock came off.
  def release_together(workers)
    workers.each { |worker| assert_equal "ready\n", worker.gets }
    hold_write_lock { workers.each { |worker| worker.puts "go" } }
  end

  def hold_write_lock
    lock = SQLite3::Database.new(@db_path)
    lock.execute("BEGIN IMMEDIATE")
    yield
    sleep HOLD_SECONDS
    released_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    lock.execute("ROLLBACK")
    released_at
  ensure
    lock&.close
  end
end
