# frozen_string_literal: true

# Money is integer cents. The constraints here back up the business rules (SPEC §4).
ActiveRecord::Schema[8.1].define do
  create_table :nonprofits, id: :string do |t|
    t.string :name, null: false
  end

  create_table :staff_members, id: :string do |t|
    t.string :nonprofit_id, null: false
    t.string :name, null: false
    t.string :role, null: false
    t.foreign_key :nonprofits
    t.check_constraint "role IN ('case_worker', 'program_manager', 'finance')", name: "staff_role"
  end

  # The (nonprofit_id, id) indexes let requests reference a row only within their own nonprofit.
  create_table :participants, id: :string do |t|
    t.string :nonprofit_id, null: false
    t.string :name, null: false
    t.index %i[nonprofit_id id], unique: true
    t.foreign_key :nonprofits
  end

  create_table :funds, id: :string do |t|
    t.string :nonprofit_id, null: false
    t.string :name, null: false
    t.integer :allocation_cents, null: false
    t.integer :committed_cents, null: false, default: 0
    t.integer :paid_cents, null: false, default: 0
    t.index %i[nonprofit_id id], unique: true
    t.foreign_key :nonprofits
    t.check_constraint "allocation_cents >= 0 AND committed_cents >= 0 AND paid_cents >= 0",
                       name: "fund_not_negative"
    t.check_constraint "committed_cents + paid_cents <= allocation_cents", name: "fund_not_overspent"
  end

  create_table :assistance_requests, id: :string do |t|
    t.string :nonprofit_id, null: false
    t.string :participant_id, null: false
    t.string :fund_id, null: false
    t.integer :amount_cents, null: false
    t.string :purpose, null: false
    t.string :status, null: false, default: "pending"
    t.string :created_by_id, null: false
    t.datetime :created_at, null: false
    t.string :idempotency_key, null: false
    t.string :decided_by_id
    t.datetime :decided_at
    t.string :paid_by_id
    t.datetime :paid_at
    t.string :payment_reference

    t.index %i[created_by_id idempotency_key], unique: true
    t.index %i[nonprofit_id payment_reference], unique: true

    t.foreign_key :nonprofits
    t.foreign_key :participants, column: %i[nonprofit_id participant_id], primary_key: %i[nonprofit_id id]
    t.foreign_key :funds, column: %i[nonprofit_id fund_id], primary_key: %i[nonprofit_id id]
    t.foreign_key :staff_members, column: :created_by_id
    t.foreign_key :staff_members, column: :decided_by_id
    t.foreign_key :staff_members, column: :paid_by_id

    t.check_constraint "amount_cents > 0", name: "request_amount_positive"
    t.check_constraint "status IN ('pending', 'approved', 'rejected', 'paid')", name: "request_status"
  end
end
