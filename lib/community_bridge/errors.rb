# frozen_string_literal: true

module CommunityBridge
  # A refusal the caller is told about, carrying one of the codes in SPEC §5.
  class Failure < StandardError
    attr_reader :code

    def initialize(code, message)
      super(message)
      @code = code
    end
  end

  # The configured identity is missing or matches no staff member.
  class UnknownIdentity < StandardError; end
end
