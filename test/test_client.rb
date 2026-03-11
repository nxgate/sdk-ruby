# frozen_string_literal: true

require_relative "test_helper"

class TestClient < Minitest::Test
  include HttpStubHelper

  def setup
    @client = NXGate::Client.new(
      client_id: "nxgate_test",
      client_secret: "test_secret",
      base_url: "https://api.nxgate.com.br"
    )
  end

  def test_initialize_with_default_base_url
    client = NXGate::Client.new(
      client_id: "id",
      client_secret: "secret"
    )

    assert_equal "https://api.nxgate.com.br", client.base_url
  end

  def test_initialize_with_custom_base_url
    client = NXGate::Client.new(
      client_id: "id",
      client_secret: "secret",
      base_url: "https://custom.api.com/"
    )

    assert_equal "https://custom.api.com", client.base_url
  end

  def test_initialize_with_hmac_secret
    client = NXGate::Client.new(
      client_id: "id",
      client_secret: "secret",
      hmac_secret: "hmac_key"
    )

    refute_nil client
  end

  def test_pix_generate_builds_correct_body
    called_with_body = nil

    # Stub token manager
    token_mgr = @client.instance_variable_get(:@token_manager)
    token_mgr.define_singleton_method(:access_token) { "fake_token" }

    # Stub HTTP request
    @client.define_singleton_method(:execute_request) do |method, path, body|
      called_with_body = body
      {
        "status" => "OK",
        "message" => "Cobranca criada",
        "paymentCode" => "00020126...",
        "idTransaction" => "tx_123",
        "paymentCodeBase64" => "base64data"
      }
    end

    result = @client.pix_generate(
      valor: 100.50,
      nome_pagador: "Joao da Silva",
      documento_pagador: "12345678901",
      webhook: "https://example.com/webhook"
    )

    assert_equal 100.50, called_with_body[:valor]
    assert_equal "Joao da Silva", called_with_body[:nome_pagador]
    assert_equal "12345678901", called_with_body[:documento_pagador]
    assert_equal "https://example.com/webhook", called_with_body[:webhook]

    assert_instance_of NXGate::PixChargeResponse, result
    assert_equal "OK", result.status
    assert_equal "tx_123", result.id_transaction
    assert_equal "00020126...", result.payment_code
    assert_equal "base64data", result.payment_code_base64
  end

  def test_pix_generate_with_split_users
    called_with_body = nil

    token_mgr = @client.instance_variable_get(:@token_manager)
    token_mgr.define_singleton_method(:access_token) { "fake_token" }

    @client.define_singleton_method(:execute_request) do |_method, _path, body|
      called_with_body = body
      { "status" => "OK", "message" => "OK", "paymentCode" => "x", "idTransaction" => "y", "paymentCodeBase64" => "z" }
    end

    @client.pix_generate(
      valor: 200.0,
      nome_pagador: "Maria",
      documento_pagador: "98765432100",
      split_users: [
        { username: "user1", percentage: 70 },
        { username: "user2", percentage: 30 }
      ]
    )

    assert_equal 2, called_with_body[:split_users].size
    assert_equal "user1", called_with_body[:split_users][0]["username"]
    assert_equal 30, called_with_body[:split_users][1]["percentage"]
  end

  def test_pix_generate_omits_nil_optional_fields
    called_with_body = nil

    token_mgr = @client.instance_variable_get(:@token_manager)
    token_mgr.define_singleton_method(:access_token) { "fake_token" }

    @client.define_singleton_method(:execute_request) do |_method, _path, body|
      called_with_body = body
      { "status" => "OK", "message" => "OK", "paymentCode" => "x", "idTransaction" => "y", "paymentCodeBase64" => "z" }
    end

    @client.pix_generate(
      valor: 50.0,
      nome_pagador: "Teste",
      documento_pagador: "00000000000"
    )

    refute called_with_body.key?(:webhook)
    refute called_with_body.key?(:descricao)
    refute called_with_body.key?(:email_pagador)
    refute called_with_body.key?(:celular)
    refute called_with_body.key?(:magic_id)
    refute called_with_body.key?(:api_key)
    refute called_with_body.key?(:split_users)
  end

  def test_pix_withdraw_builds_correct_body
    called_with_body = nil

    token_mgr = @client.instance_variable_get(:@token_manager)
    token_mgr.define_singleton_method(:access_token) { "fake_token" }

    @client.define_singleton_method(:execute_request) do |_method, _path, body|
      called_with_body = body
      { "status" => "OK", "message" => "Saque realizado", "internalreference" => "ref_789" }
    end

    result = @client.pix_withdraw(
      valor: 50.0,
      chave_pix: "joao@email.com",
      tipo_chave: "EMAIL"
    )

    assert_equal 50.0, called_with_body[:valor]
    assert_equal "joao@email.com", called_with_body[:chave_pix]
    assert_equal "EMAIL", called_with_body[:tipo_chave]

    assert_instance_of NXGate::PixWithdrawResponse, result
    assert_equal "OK", result.status
    assert_equal "ref_789", result.internal_reference
  end

  def test_pix_withdraw_uppercases_tipo_chave
    called_with_body = nil

    token_mgr = @client.instance_variable_get(:@token_manager)
    token_mgr.define_singleton_method(:access_token) { "fake_token" }

    @client.define_singleton_method(:execute_request) do |_method, _path, body|
      called_with_body = body
      { "status" => "OK", "message" => "OK", "internalreference" => "ref" }
    end

    @client.pix_withdraw(valor: 10.0, chave_pix: "key", tipo_chave: "cpf")

    assert_equal "CPF", called_with_body[:tipo_chave]
  end

  def test_pix_withdraw_invalid_tipo_chave_raises_error
    error = assert_raises(NXGate::Error) do
      @client.pix_withdraw(valor: 10.0, chave_pix: "key", tipo_chave: "INVALID")
    end

    assert_equal "INVALID_KEY_TYPE", error.code
    assert_includes error.description, "INVALID"
  end

  def test_pix_withdraw_all_valid_key_types
    token_mgr = @client.instance_variable_get(:@token_manager)
    token_mgr.define_singleton_method(:access_token) { "fake_token" }

    @client.define_singleton_method(:execute_request) do |_method, _path, _body|
      { "status" => "OK", "message" => "OK", "internalreference" => "ref" }
    end

    %w[CPF CNPJ PHONE EMAIL RANDOM].each do |key_type|
      result = @client.pix_withdraw(valor: 10.0, chave_pix: "key", tipo_chave: key_type)
      assert_instance_of NXGate::PixWithdrawResponse, result
    end
  end

  def test_get_balance_returns_balance_response
    token_mgr = @client.instance_variable_get(:@token_manager)
    token_mgr.define_singleton_method(:access_token) { "fake_token" }

    @client.define_singleton_method(:execute_request) do |method, path, _body|
      assert_equal :get, method
      assert_equal "/v1/balance", path
      { "balance" => 1500.75, "blocked" => 200.0, "available" => 1300.75 }
    end

    result = @client.get_balance

    assert_instance_of NXGate::BalanceResponse, result
    assert_equal 1500.75, result.balance
    assert_equal 200.0, result.blocked
    assert_equal 1300.75, result.available
  end

  def test_get_transaction_returns_transaction_response
    token_mgr = @client.instance_variable_get(:@token_manager)
    token_mgr.define_singleton_method(:access_token) { "fake_token" }

    @client.define_singleton_method(:execute_request) do |method, path, _body|
      assert_equal :get, method
      assert_includes path, "/v1/transactions"
      assert_includes path, "type=cash-in"
      assert_includes path, "txid=tx_abc"
      {
        "idTransaction" => "tx_abc",
        "status" => "PAID",
        "amount" => 100.0,
        "paidAt" => "2025-01-15T10:30:00Z",
        "endToEnd" => "e2e_123"
      }
    end

    result = @client.get_transaction(type: "cash-in", txid: "tx_abc")

    assert_instance_of NXGate::TransactionResponse, result
    assert_equal "tx_abc", result.id_transaction
    assert_equal "PAID", result.status
    assert_equal 100.0, result.amount
    assert_equal "e2e_123", result.end_to_end
  end

  def test_version_is_defined
    refute_nil NXGate::VERSION
    assert_match(/\A\d+\.\d+\.\d+\z/, NXGate::VERSION)
  end
end
