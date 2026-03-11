# frozen_string_literal: true

module NXGate
  # Erro personalizado para respostas da API NXGATE.
  #
  # Atributos:
  #   code        - Codigo interno retornado pela API (ex.: "INVALID_TOKEN")
  #   title       - Titulo curto do erro
  #   description - Descricao detalhada
  #   http_status - Codigo HTTP da resposta (ex.: 401, 422, 503)
  class Error < StandardError
    attr_reader :code, :title, :description, :http_status

    def initialize(message = nil, code: nil, title: nil, description: nil, http_status: nil)
      @code        = code
      @title       = title
      @description = description
      @http_status = http_status

      full_message = build_message(message)
      super(full_message)
    end

    def to_h
      {
        code: @code,
        title: @title,
        description: @description,
        http_status: @http_status
      }
    end

    private

    def build_message(message)
      return message if message

      parts = []
      parts << "[#{@code}]" if @code
      parts << @title if @title
      parts << "- #{@description}" if @description
      parts << "(HTTP #{@http_status})" if @http_status
      parts.empty? ? "NXGate API Error" : parts.join(" ")
    end
  end

  # Erro de autenticacao (401)
  class AuthenticationError < Error; end

  # Erro de timeout na conexao
  class TimeoutError < Error; end

  # Erro quando o servico esta indisponivel (503) apos retentativas
  class ServiceUnavailableError < Error; end
end
