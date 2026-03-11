# frozen_string_literal: true

require "net/http"
require "json"
require "uri"

module NXGate
  # Gerencia tokens OAuth2 com cache automatico e renovacao.
  #
  # O token e cacheado e renovado automaticamente 60 segundos antes
  # da expiracao para evitar falhas por token expirado.
  class TokenManager
    # Margem de seguranca em segundos antes da expiracao para renovar o token.
    EXPIRY_MARGIN = 60

    # @param base_url [String] URL base da API
    # @param client_id [String] ID do cliente
    # @param client_secret [String] Segredo do cliente
    # @param hmac_signer [HmacSigner, nil] Assinador HMAC opcional
    def initialize(base_url:, client_id:, client_secret:, hmac_signer: nil)
      @base_url = base_url
      @client_id = client_id
      @client_secret = client_secret
      @hmac_signer = hmac_signer
      @token = nil
      @expires_at = nil
      @mutex = Mutex.new
    end

    # Retorna um token valido, renovando se necessario.
    # Thread-safe via Mutex.
    #
    # @return [String] Token de acesso Bearer
    # @raise [NXGate::AuthenticationError] Se a autenticacao falhar
    def access_token
      @mutex.synchronize do
        fetch_token if token_expired?
        @token
      end
    end

    # Forca a renovacao do token na proxima chamada.
    def invalidate!
      @mutex.synchronize do
        @token = nil
        @expires_at = nil
      end
    end

    private

    def token_expired?
      @token.nil? || @expires_at.nil? || Time.now >= @expires_at
    end

    def fetch_token
      uri = URI("#{@base_url}/oauth2/token")
      body = JSON.generate({
        grant_type: "client_credentials",
        client_id: @client_id,
        client_secret: @client_secret
      })

      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = (uri.scheme == "https")
      http.open_timeout = 10
      http.read_timeout = 15

      request = Net::HTTP::Post.new(uri.path)
      request["Content-Type"] = "application/json"
      request["Accept"] = "application/json"

      if @hmac_signer
        hmac_headers = @hmac_signer.sign(method: "POST", path: uri.path, body: body)
        hmac_headers.each { |key, value| request[key] = value }
      end

      request.body = body

      response = http.request(request)

      unless response.is_a?(Net::HTTPSuccess)
        parsed = parse_error_body(response.body)
        raise AuthenticationError.new(
          code: parsed[:code] || "AUTH_FAILED",
          title: parsed[:title] || "Falha na autenticacao",
          description: parsed[:description] || response.body,
          http_status: response.code.to_i
        )
      end

      data = JSON.parse(response.body)
      @token = data["access_token"]
      expires_in = (data["expires_in"] || 3600).to_i
      @expires_at = Time.now + expires_in - EXPIRY_MARGIN
    end

    def parse_error_body(body)
      data = JSON.parse(body)
      {
        code: data["code"] || data["error"],
        title: data["title"] || data["error_description"],
        description: data["description"] || data["message"]
      }
    rescue JSON::ParserError
      { code: nil, title: nil, description: body }
    end
  end
end
