# frozen_string_literal: true

require_relative "test_helper"

class TestError < Minitest::Test
  def test_error_with_all_attributes
    error = NXGate::Error.new(
      code: "INVALID_TOKEN",
      title: "Token invalido",
      description: "O token fornecido expirou",
      http_status: 401
    )

    assert_equal "INVALID_TOKEN", error.code
    assert_equal "Token invalido", error.title
    assert_equal "O token fornecido expirou", error.description
    assert_equal 401, error.http_status
    assert_includes error.message, "INVALID_TOKEN"
    assert_includes error.message, "Token invalido"
  end

  def test_error_with_custom_message
    error = NXGate::Error.new("Mensagem personalizada")

    assert_equal "Mensagem personalizada", error.message
    assert_nil error.code
    assert_nil error.title
  end

  def test_error_default_message
    error = NXGate::Error.new

    assert_equal "NXGate API Error", error.message
  end

  def test_error_to_h
    error = NXGate::Error.new(
      code: "ERR_001",
      title: "Erro",
      description: "Detalhe",
      http_status: 500
    )

    hash = error.to_h
    assert_equal "ERR_001", hash[:code]
    assert_equal "Erro", hash[:title]
    assert_equal "Detalhe", hash[:description]
    assert_equal 500, hash[:http_status]
  end

  def test_error_is_standard_error
    assert_kind_of StandardError, NXGate::Error.new
  end

  def test_authentication_error_inherits_from_error
    error = NXGate::AuthenticationError.new(
      code: "AUTH_FAILED",
      http_status: 401
    )

    assert_kind_of NXGate::Error, error
    assert_equal 401, error.http_status
  end

  def test_timeout_error_inherits_from_error
    error = NXGate::TimeoutError.new("Conexao expirada")

    assert_kind_of NXGate::Error, error
    assert_equal "Conexao expirada", error.message
  end

  def test_service_unavailable_error_inherits_from_error
    error = NXGate::ServiceUnavailableError.new(
      code: "SERVICE_UNAVAILABLE",
      http_status: 503
    )

    assert_kind_of NXGate::Error, error
    assert_equal 503, error.http_status
  end

  def test_error_message_format_with_code_and_title
    error = NXGate::Error.new(code: "E001", title: "Titulo")

    assert_equal "[E001] Titulo", error.message
  end

  def test_error_message_format_with_all_parts
    error = NXGate::Error.new(
      code: "E001",
      title: "Titulo",
      description: "Detalhe",
      http_status: 422
    )

    assert_includes error.message, "[E001]"
    assert_includes error.message, "Titulo"
    assert_includes error.message, "Detalhe"
    assert_includes error.message, "(HTTP 422)"
  end
end
