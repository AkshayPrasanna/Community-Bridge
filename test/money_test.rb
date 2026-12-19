# frozen_string_literal: true

require "test_helper"

# BR-5: amounts are positive USD, exact to the cent.
class MoneyTest < Minitest::Test
  Money = CommunityBridge::Money

  def test_reads_decimal_text_as_exact_cents
    { "300" => 30_000, "300.5" => 30_050, "300.05" => 30_005, "0.01" => 1, "0.29" => 29,
      "9999999.99" => 999_999_999 }.each do |text, cents|
      assert_equal cents, Money.parse(text), text
    end
  end

  def test_refuses_anything_else
    bad = ["0", "0.00", "-5", "+5", "10.005", "1,000", "$300", "", " 5", "5 ", "5\n",
           "300.00\nanything", "0300", "1e3", ".50", "10000000", "abc", "\u0665", "\xff",
           300, 300.0, nil, ["5"]]

    bad.each do |value|
      error = assert_raises(CommunityBridge::Failure, value.inspect) { Money.parse(value) }
      assert_equal "VALIDATION_ERROR", error.code
    end
  end

  def test_writes_cents_with_two_decimals
    { 0 => "0.00", 5 => "0.05", 29 => "0.29", 30_000 => "300.00", 999_999_999 => "9999999.99" }
      .each { |cents, text| assert_equal text, Money.format(cents) }
  end
end
