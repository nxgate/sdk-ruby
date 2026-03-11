# frozen_string_literal: true

require_relative "test_helper"

class TestWebhook < Minitest::Test
  def test_parse_cash_in_paid_json_string
    payload = JSON.generate({
      type: "QR_CODE_COPY_AND_PASTE_PAID",
      data: {
        amount: 100.50,
        status: "PAID",
        worked: true,
        tag: "tag123",
        tx_id: "tx_abc",
        end_to_end: "e2e_xyz"
      }
    })

    event = NXGate::Webhook.parse(payload)

    assert_equal "QR_CODE_COPY_AND_PASTE_PAID", event.type
    assert_equal 100.50, event.data[:amount]
    assert_equal "PAID", event.data[:status]
    assert_equal true, event.data[:worked]
    assert_equal "tag123", event.data[:tag]
    assert_equal "tx_abc", event.data[:tx_id]
    assert_equal "e2e_xyz", event.data[:end_to_end]
    assert event.cash_in?
    refute event.cash_out?
    assert event.success?
    refute event.refunded?
    refute event.error?
  end

  def test_parse_cash_in_refunded
    payload = {
      "type" => "QR_CODE_COPY_AND_PASTE_REFUNDED",
      "data" => {
        "amount" => 50.0,
        "status" => "REFUNDED"
      }
    }

    event = NXGate::Webhook.parse(payload)

    assert_equal "QR_CODE_COPY_AND_PASTE_REFUNDED", event.type
    assert event.cash_in?
    assert event.refunded?
    refute event.success?
  end

  def test_parse_cash_out_success
    payload = JSON.generate({
      type: "PIX_CASHOUT_SUCCESS",
      worked: true,
      status: "SUCCESS",
      idTransaction: "tx_123",
      amount: 200.0,
      key: "joao@email.com"
    })

    event = NXGate::Webhook.parse(payload)

    assert_equal "PIX_CASHOUT_SUCCESS", event.type
    assert_equal 200.0, event.data[:amount]
    assert_equal "SUCCESS", event.data[:status]
    assert_equal true, event.data[:worked]
    assert_equal "tx_123", event.data[:id_transaction]
    assert_equal "joao@email.com", event.data[:key]
    assert event.cash_out?
    refute event.cash_in?
    assert event.success?
  end

  def test_parse_cash_out_error
    payload = {
      "type" => "PIX_CASHOUT_ERROR",
      "worked" => false,
      "status" => "ERROR",
      "idTransaction" => "tx_456",
      "amount" => 75.0,
      "key" => "12345678901"
    }

    event = NXGate::Webhook.parse(payload)

    assert_equal "PIX_CASHOUT_ERROR", event.type
    assert event.cash_out?
    assert event.error?
    refute event.success?
  end

  def test_parse_cash_out_refunded
    payload = { "type" => "PIX_CASHOUT_REFUNDED", "amount" => 30.0 }

    event = NXGate::Webhook.parse(payload)

    assert event.refunded?
    assert event.cash_out?
  end

  def test_parse_hash_with_symbol_keys
    payload = {
      type: "PIX_CASHOUT_SUCCESS",
      worked: true,
      status: "SUCCESS",
      amount: 100.0
    }

    event = NXGate::Webhook.parse(payload)

    assert_equal "PIX_CASHOUT_SUCCESS", event.type
    assert event.success?
  end

  def test_parse_invalid_json_raises_error
    assert_raises(NXGate::Error) do
      NXGate::Webhook.parse("{invalid json")
    end
  end

  def test_parse_unknown_type_raises_error
    error = assert_raises(NXGate::Error) do
      NXGate::Webhook.parse({ "type" => "UNKNOWN_EVENT" })
    end

    assert_equal "INVALID_WEBHOOK", error.code
    assert_includes error.description, "UNKNOWN_EVENT"
  end

  def test_parse_nil_type_raises_error
    assert_raises(NXGate::Error) do
      NXGate::Webhook.parse({ "data" => {} })
    end
  end

  def test_parse_invalid_payload_type_raises_error
    error = assert_raises(NXGate::Error) do
      NXGate::Webhook.parse(12345)
    end

    assert_equal "INVALID_PAYLOAD", error.code
  end

  def test_raw_data_is_preserved
    payload = {
      "type" => "PIX_CASHOUT_SUCCESS",
      "worked" => true,
      "status" => "OK",
      "custom_field" => "value"
    }

    event = NXGate::Webhook.parse(payload)

    assert_equal payload, event.raw
  end

  def test_valid_type_returns_true_for_known_types
    NXGate::Webhook::ALL_TYPES.each do |type|
      assert NXGate::Webhook.valid_type?(type), "Expected #{type} to be valid"
    end
  end

  def test_valid_type_returns_false_for_unknown_type
    refute NXGate::Webhook.valid_type?("UNKNOWN")
  end

  def test_cash_in_with_missing_data_key
    payload = { "type" => "QR_CODE_COPY_AND_PASTE_PAID" }

    event = NXGate::Webhook.parse(payload)

    assert event.cash_in?
    assert_nil event.data[:amount]
  end
end
