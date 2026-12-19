# frozen_string_literal: true

require "bundler/setup"
require "minitest/autorun"
require "tmpdir"
require "community_bridge"

# Gives each test its own freshly seeded database file. Nothing is mocked.
module SeededDatabase
  TABLES = %w[nonprofits staff_members participants funds assistance_requests].freeze

  def setup
    super
    @db_dir = Dir.mktmpdir("community-bridge-test")
    @db_path = File.join(@db_dir, "test.sqlite3")
    CommunityBridge::DB.reset!(@db_path)
  end

  def teardown
    ActiveRecord::Base.remove_connection
    FileUtils.remove_entry(@db_dir)
    super
  end

  # Every business row, to show that a refused call changed nothing.
  def snapshot
    TABLES.to_h do |table|
      rows = ActiveRecord::Base.lease_connection.select_all("SELECT * FROM #{table} ORDER BY id")
      [table, rows.to_a]
    end
  end
end

# Shorthand for calling the service as one of the seeded staff.
module ServiceCalls
  def service(identity)
    CommunityBridge::Service.new(CommunityBridge::Actor.resolve(identity))
  end

  def request_fields(**overrides)
    { participant_id: "p_bridge_ana", fund_id: "f_bridge_general", amount: "300.00",
      purpose: "December rent", idempotency_key: SecureRandom.uuid }.merge(overrides)
  end

  def submit(as: "bridge-caseworker", **overrides)
    service(as).create_request(**request_fields(**overrides)).dig(:request, :id)
  end

  def approve(id, as: "bridge-manager")
    service(as).approve_request(request_id: id)
  end

  def reject(id, as: "bridge-manager")
    service(as).reject_request(request_id: id)
  end

  def pay(id, reference: "CHK-#{SecureRandom.hex(4)}", as: "bridge-finance")
    service(as).record_payment(request_id: id, payment_reference: reference)
  end

  def status_of(id, as: "bridge-finance")
    service(as).get_request(request_id: id).dig(:request, :status)
  end

  # [committed, paid, available]
  def balances(fund_id = "f_bridge_general", as: "bridge-finance")
    service(as).get_funding_summary(fund_id: fund_id)[:funds].first.values_at(:committed, :paid, :available)
  end

  # The SQL statements sent while the block runs.
  def sql_from(&)
    statements = []
    record = ->(*, payload) { statements << payload[:sql] unless payload[:name] == "SCHEMA" }
    ActiveSupport::Notifications.subscribed(record, "sql.active_record", &)
    statements
  end

  def assert_refused(code, &)
    error = assert_raises(CommunityBridge::Failure, &)
    assert_equal code, error.code, error.message
    error
  end
end
