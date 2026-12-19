# frozen_string_literal: true

module CommunityBridge
  # The caller: who they are, which nonprofit they belong to and their role.
  Actor = Data.define(:id, :nonprofit_id, :role) do
    # The only way an identity becomes a caller. It comes from server configuration, never a tool call.
    def self.resolve(identity)
      staff = StaffMember.find_by(id: identity) unless identity.to_s.empty?
      return new(id: staff.id, nonprofit_id: staff.nonprofit_id, role: staff.role) if staff

      raise UnknownIdentity, identity.to_s.empty? ? "No identity configured." : "Unknown identity."
    end
  end

  # SPEC §6. Which roles may use which action.
  module Policy
    ALL_STAFF = %w[case_worker program_manager finance].freeze

    PERMISSIONS = {
      list_participants: ALL_STAFF,
      list_funds: ALL_STAFF,
      get_request: ALL_STAFF,
      list_requests: ALL_STAFF,
      get_funding_summary: ALL_STAFF,
      create_request: %w[case_worker].freeze,
      approve_request: %w[program_manager].freeze,
      reject_request: %w[program_manager].freeze,
      record_payment: %w[finance].freeze
    }.freeze

    def self.allow!(actor, action)
      return if PERMISSIONS.fetch(action).include?(actor.role)

      raise Failure.new("FORBIDDEN", "The #{actor.role} role may not use #{action}.")
    end
  end
end
