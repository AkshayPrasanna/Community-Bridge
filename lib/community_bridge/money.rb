# frozen_string_literal: true

module CommunityBridge
  # USD as integer cents. Text is parsed digit by digit, so floating point never touches an amount.
  module Money
    # \A and \z, not ^ and $: in Ruby those match at every line break.
    PATTERN = /\A(?<dollars>0|[1-9][0-9]{0,6})(?:\.(?<cents>[0-9]{1,2}))?\z/

    def self.parse(text)
      match = PATTERN.match(text) if text.is_a?(String) && text.valid_encoding?
      total = match ? (match[:dollars].to_i * 100) + match[:cents].to_s.ljust(2, "0").to_i : 0
      return total if total.positive?

      raise Failure.new("VALIDATION_ERROR",
                        'amount must be a string such as "300.00": more than 0, at most 9999999.99.')
    end

    def self.format(cents)
      "#{cents / 100}.#{(cents % 100).to_s.rjust(2, '0')}"
    end
  end
end
