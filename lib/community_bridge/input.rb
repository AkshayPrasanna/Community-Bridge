# frozen_string_literal: true

module CommunityBridge
  # Field rules from SPEC §3. The MCP schemas check inputs first; these hold without them.
  module Input
    IDEMPOTENCY_KEY = /\A[A-Za-z0-9._:-]{8,100}\z/
    PAYMENT_REFERENCE = %r{\A[A-Za-z0-9._/-]{1,64}\z}
    STATUSES = %w[pending approved rejected paid].freeze
    MAX_ID = 64
    MAX_PURPOSE = 500
    SURROUNDING_SPACE = /\A[[:space:]]+|[[:space:]]+\z/

    def self.id!(value, name)
      return value if text?(value) && value.length.between?(1, MAX_ID)

      invalid!("#{name} must be a string of 1 to #{MAX_ID} characters.")
    end

    def self.purpose!(value)
      invalid!("purpose must be text of at most #{MAX_PURPOSE} characters.") unless
        text?(value) && value.length <= MAX_PURPOSE

      trimmed = value.gsub(SURROUNDING_SPACE, "")
      trimmed.empty? ? invalid!("purpose must not be blank.") : trimmed
    end

    def self.idempotency_key!(value)
      return value if text?(value) && IDEMPOTENCY_KEY.match?(value)

      invalid!("idempotency_key must be 8 to 100 characters from A-Z a-z 0-9 . _ : -")
    end

    def self.payment_reference!(value)
      return value if text?(value) && PAYMENT_REFERENCE.match?(value)

      invalid!("payment_reference must be 1 to 64 characters from A-Z a-z 0-9 . _ / -")
    end

    def self.status!(value)
      return value if value.nil? || STATUSES.include?(value)

      invalid!("status must be one of #{STATUSES.join(', ')}.")
    end

    def self.text?(value)
      value.is_a?(String) && value.valid_encoding?
    end

    def self.invalid!(message)
      raise Failure.new("VALIDATION_ERROR", message)
    end
    private_class_method :text?, :invalid!
  end
end
