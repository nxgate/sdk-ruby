# frozen_string_literal: true

require_relative "test_helper"

class TestHmacSigner < Minitest::Test
  def setup
    @signer = NXGate::HmacSigner.new(
      client_id: "nxgate_test_123",
      hmac_secret: "my_secret_key"
    )
  end

  def test_sign_returns_required_headers
    headers = @signer.sign(method: "POST", path: "/pix/gerar", body: '{"valor":100}')

    assert_equal "nxgate_test_123", headers["X-Client-ID"]
    refute_nil headers["X-HMAC-Signature"]
    refute_nil headers["X-HMAC-Timestamp"]
    refute_nil headers["X-HMAC-Nonce"]
  end

  def test_sign_generates_base64_signature
    headers = @signer.sign(method: "POST", path: "/pix/gerar", body: '{"valor":100}')

    signature = headers["X-HMAC-Signature"]
    # Base64 valido nao deve ter espacos ou newlines
    assert_match(/\A[A-Za-z0-9+\/]+=*\z/, signature)
  end

  def test_sign_timestamp_is_iso8601
    headers = @signer.sign(method: "GET", path: "/v1/balance")

    timestamp = headers["X-HMAC-Timestamp"]
    # Deve ser um formato ISO 8601 valido
    parsed = Time.iso8601(timestamp)
    refute_nil parsed
  end

  def test_sign_nonce_is_unique
    headers1 = @signer.sign(method: "GET", path: "/v1/balance")
    headers2 = @signer.sign(method: "GET", path: "/v1/balance")

    refute_equal headers1["X-HMAC-Nonce"], headers2["X-HMAC-Nonce"]
  end

  def test_sign_different_methods_produce_different_signatures
    headers_get = @signer.sign(method: "GET", path: "/v1/balance")
    headers_post = @signer.sign(method: "POST", path: "/v1/balance")

    refute_equal headers_get["X-HMAC-Signature"], headers_post["X-HMAC-Signature"]
  end

  def test_sign_empty_body_for_get
    headers = @signer.sign(method: "GET", path: "/v1/balance")

    refute_nil headers["X-HMAC-Signature"]
  end

  def test_sign_method_is_uppercased
    headers_lower = @signer.sign(method: "post", path: "/test")
    headers_upper = @signer.sign(method: "POST", path: "/test")

    # Ambos devem produzir assinaturas validas (metodo e sempre uppercase internamente)
    refute_nil headers_lower["X-HMAC-Signature"]
    refute_nil headers_upper["X-HMAC-Signature"]
  end

  def test_verify_valid_signature
    method = "POST"
    path = "/pix/gerar"
    body = '{"valor":100}'
    timestamp = Time.now.utc.iso8601
    nonce = "unique-nonce-123"

    # Gera a assinatura manualmente
    payload = "#{method}\n#{path}\n#{timestamp}\n#{nonce}\n#{body}"
    digest = OpenSSL::Digest.new("SHA256")
    hmac = OpenSSL::HMAC.digest(digest, "my_secret_key", payload)
    signature = Base64.strict_encode64(hmac)

    assert @signer.verify(
      method: method,
      path: path,
      timestamp: timestamp,
      nonce: nonce,
      body: body,
      signature: signature
    )
  end

  def test_verify_invalid_signature
    refute @signer.verify(
      method: "POST",
      path: "/pix/gerar",
      timestamp: Time.now.utc.iso8601,
      nonce: "nonce",
      body: "body",
      signature: "invalida=="
    )
  end

  def test_verify_tampered_body
    method = "POST"
    path = "/pix/gerar"
    body = '{"valor":100}'
    timestamp = Time.now.utc.iso8601
    nonce = "unique-nonce-456"

    payload = "#{method}\n#{path}\n#{timestamp}\n#{nonce}\n#{body}"
    digest = OpenSSL::Digest.new("SHA256")
    hmac = OpenSSL::HMAC.digest(digest, "my_secret_key", payload)
    signature = Base64.strict_encode64(hmac)

    # Corpo adulterado
    refute @signer.verify(
      method: method,
      path: path,
      timestamp: timestamp,
      nonce: nonce,
      body: '{"valor":999}',
      signature: signature
    )
  end

  def test_different_secrets_produce_different_signatures
    signer2 = NXGate::HmacSigner.new(
      client_id: "nxgate_test_123",
      hmac_secret: "another_secret"
    )

    headers1 = @signer.sign(method: "GET", path: "/test")
    headers2 = signer2.sign(method: "GET", path: "/test")

    refute_equal headers1["X-HMAC-Signature"], headers2["X-HMAC-Signature"]
  end
end
