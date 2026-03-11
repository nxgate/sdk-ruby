# frozen_string_literal: true

require "minitest/autorun"
require "json"
require "net/http"
require "webrick"

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)
require "nxgate"

# Modulo auxiliar para testes com stubs de HTTP.
module HttpStubHelper
  # Cria um stub de resposta HTTP.
  def stub_http_response(status:, body:, headers: {})
    response_class = case status
    when 200 then Net::HTTPOK
    when 201 then Net::HTTPCreated
    when 401 then Net::HTTPUnauthorized
    when 422 then Net::HTTPUnprocessableEntity
    when 503 then Net::HTTPServiceUnavailable
    else Net::HTTPResponse
    end

    response = response_class.new("1.1", status.to_s, "")
    response.instance_variable_set(:@body, body.is_a?(String) ? body : JSON.generate(body))
    response.instance_variable_set(:@read, true)
    headers.each { |k, v| response[k] = v }
    response
  end

  # Token de resposta padrao para autenticacao.
  def token_response_body
    {
      "access_token" => "test_token_abc123",
      "token_type" => "Bearer",
      "expires_in" => 3600
    }
  end
end
