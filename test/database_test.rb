# frozen_string_literal: true

require "test_helper"

# NFR-2 and NFR-3 (setup, reset, persistence) and the database-level guards from SPEC §4.
class DatabaseTest < Minitest::Test
  include SeededDatabase
  include CommunityBridge

  def test_seed_gives_each_nonprofit_one_staff_member_per_role
    %w[bridge northside].each do |prefix|
      roles = StaffMember.where("id LIKE ?", "#{prefix}-%").pluck(:id, :role).to_h

      assert_equal({ "#{prefix}-caseworker" => "case_worker",
                     "#{prefix}-manager" => "program_manager",
                     "#{prefix}-finance" => "finance" }, roles)
    end
  end

  def test_seed_funds_and_participants_match_the_spec
    assert_equal({ "f_bridge_general" => 1_000_000, "f_bridge_transport" => 50_000,
                   "f_north_housing" => 1_000_000, "f_north_utility" => 75_000 },
                 Fund.pluck(:id, :allocation_cents).to_h)
    assert_equal %w[p_bridge_ana p_bridge_ben p_north_carla p_north_dev], Participant.order(:id).ids
    assert_equal 0, Fund.sum(:committed_cents) + Fund.sum(:paid_cents)
    assert_equal 0, AssistanceRequest.count
  end

  def test_reset_restores_exactly_the_seed_data
    seeded = snapshot
    create_request
    Fund.where(id: "f_bridge_general").update_all(committed_cents: 30_000)

    DB.reset!(@db_path)

    assert_equal seeded, snapshot
  end

  # Another process may be reading while the reset runs.
  def test_a_reader_sees_the_old_data_until_the_reset_is_complete
    create_request
    reader = SQLite3::Database.new(@db_path)
    count = -> { reader.get_first_value("SELECT COUNT(*) FROM assistance_requests") }
    seen = []
    look = lambda do |*, payload|
      seen << count.call if payload[:sql].start_with?("DROP", "CREATE", "INSERT")
    end

    ActiveSupport::Notifications.subscribed(look, "sql.active_record") { DB.reset!(@db_path) }

    assert_equal [1], seen.uniq
    assert_equal 0, count.call
  ensure
    reader&.close
  end

  def test_data_survives_reconnecting
    create_request(id: "req_kept")

    ActiveRecord::Base.remove_connection
    DB.connect(@db_path)

    assert_equal "pending", AssistanceRequest.find("req_kept").status
  end

  def test_normal_startup_does_not_create_a_missing_database
    missing = File.join(@db_dir, "missing.sqlite3")

    error = assert_raises(DB::NotSetUp) { DB.connect(missing) }

    assert_includes error.message, "rake db:reset"
    refute_path_exists missing
  end

  def test_database_refuses_to_overspend_a_fund
    fund = Fund.where(id: "f_bridge_transport")

    assert_raises(ActiveRecord::CheckViolation) { fund.update_all(committed_cents: 50_001) }
    assert_raises(ActiveRecord::CheckViolation) { fund.update_all(committed_cents: 30_000, paid_cents: 20_001) }
    assert_raises(ActiveRecord::CheckViolation) { fund.update_all(committed_cents: -1) }
    assert_equal 50_000, fund.first.available_cents
  end

  def test_database_refuses_bad_amounts_statuses_and_roles
    assert_raises(ActiveRecord::CheckViolation) { create_request(amount_cents: 0) }
    assert_raises(ActiveRecord::CheckViolation) { create_request(status: "cancelled") }
    assert_raises(ActiveRecord::CheckViolation) do
      StaffMember.create!(id: "x", nonprofit_id: "np_bridge", name: "x", role: "admin")
    end
  end

  def test_database_refuses_another_nonprofits_participant_or_fund
    assert_raises(ActiveRecord::InvalidForeignKey) { create_request(participant_id: "p_north_carla") }
    assert_raises(ActiveRecord::InvalidForeignKey) { create_request(fund_id: "f_north_housing") }
    assert_equal 0, AssistanceRequest.count
  end

  def test_database_refuses_a_reused_idempotency_key_or_payment_reference
    create_request(idempotency_key: "key-00000001", payment_reference: "CHK-1")

    assert_raises(ActiveRecord::RecordNotUnique) { create_request(idempotency_key: "key-00000001") }
    assert_raises(ActiveRecord::RecordNotUnique) { create_request(payment_reference: "CHK-1") }
  end

  def test_two_nonprofits_may_use_the_same_payment_reference
    create_request(payment_reference: "CHK-1")
    create_request(nonprofit_id: "np_northside", participant_id: "p_north_carla",
                   fund_id: "f_north_housing", created_by_id: "northside-caseworker",
                   payment_reference: "CHK-1")

    assert_equal 2, AssistanceRequest.where(payment_reference: "CHK-1").count
  end

  private

  def create_request(**overrides)
    AssistanceRequest.create!({
      id: "req_#{SecureRandom.hex(6)}", nonprofit_id: "np_bridge", participant_id: "p_bridge_ana",
      fund_id: "f_bridge_general", amount_cents: 30_000, purpose: "Rent",
      created_by_id: "bridge-caseworker", idempotency_key: SecureRandom.uuid
    }.merge(overrides))
  end
end
