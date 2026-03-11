# frozen_string_literal: true

require "net/http"
require "json"
require "uri"

module NXGate
  # Cliente principal da SDK NXGATE PIX.
  #
  # Gerencia autenticacao, assinatura HMAC, retentativas e todas
  # as operacoes da API PIX.
  #
  # @example Uso basico
  #   client = NXGate::Client.new(
  #     client_id: "nxgate_xxx",
  #     client_secret: "secret"
  #   )
  #   charge = client.pix_generate(valor: 100.0, nome_pagador: "Joao", documento_pagador: "12345678901")
  #
  class Client
    DEFAULT_BASE_URL = "https://api.nxgate.com.br"
    DEFAULT_TIMEOUT = 30
    MAX_RETRIES = 2
    RETRY_BASE_DELAY = 1.0 # segundos

    attr_reader :base_url

    # @param client_id [String] ID do cliente NXGATE
    # @param client_secret [String] Segredo do cliente NXGATE
    # @param hmac_secret [String, nil] Segredo HMAC (opcional). Quando fornecido, todas as requisicoes serao assinadas.
    # @param base_url [String] URL base da API (padrao: https://api.nxgate.com.br)
    # @param timeout [Integer] Timeout em segundos para requisicoes HTTP (padrao: 30)
    def initialize(client_id:, client_secret:, hmac_secret: nil, base_url: DEFAULT_BASE_URL, timeout: DEFAULT_TIMEOUT)
      @client_id = client_id
      @client_secret = client_secret
      @base_url = base_url.chomp("/")
      @timeout = timeout

      @hmac_signer = if hmac_secret
        HmacSigner.new(client_id: client_id, hmac_secret: hmac_secret)
      end

      @token_manager = TokenManager.new(
        base_url: @base_url,
        client_id: client_id,
        client_secret: client_secret,
        hmac_signer: @hmac_signer
      )
    end

    # Gera uma cobranca PIX (cash-in) e retorna o QR Code.
    #
    # @param valor [Float] Valor da cobranca (obrigatorio)
    # @param nome_pagador [String] Nome do pagador (obrigatorio)
    # @param documento_pagador [String] CPF ou CNPJ do pagador (obrigatorio)
    # @param forcar_pagador [Boolean, nil] Forcar dados do pagador
    # @param email_pagador [String, nil] Email do pagador
    # @param celular [String, nil] Celular do pagador
    # @param descricao [String, nil] Descricao da cobranca
    # @param webhook [String, nil] URL de webhook para notificacoes
    # @param magic_id [String, nil] ID magico para rastreamento
    # @param api_key [String, nil] Chave de API adicional
    # @param split_users [Array<Hash>, nil] Lista de split de pagamento [{username:, percentage:}]
    # @return [NXGate::PixChargeResponse] Resposta com QR Code e dados da cobranca
    # @raise [NXGate::Error] Se a requisicao falhar
    def pix_generate(valor:, nome_pagador:, documento_pagador:, forcar_pagador: nil,
                     email_pagador: nil, celular: nil, descricao: nil, webhook: nil,
                     magic_id: nil, api_key: nil, split_users: nil)
      body = {
        valor: valor,
        nome_pagador: nome_pagador,
        documento_pagador: documento_pagador
      }

      body[:forcar_pagador] = forcar_pagador unless forcar_pagador.nil?
      body[:email_pagador] = email_pagador if email_pagador
      body[:celular] = celular if celular
      body[:descricao] = descricao if descricao
      body[:webhook] = webhook if webhook
      body[:magic_id] = magic_id if magic_id
      body[:api_key] = api_key if api_key

      if split_users
        body[:split_users] = split_users.map do |user|
          if user.is_a?(SplitUser)
            user.to_h
          else
            { "username" => user[:username] || user["username"],
              "percentage" => user[:percentage] || user["percentage"] }
          end
        end
      end

      data = post("/pix/gerar", body)
      PixChargeResponse.from_hash(data)
    end

    # Realiza um saque PIX (cash-out).
    #
    # @param valor [Float] Valor do saque (obrigatorio)
    # @param chave_pix [String] Chave PIX de destino (obrigatorio)
    # @param tipo_chave [String] Tipo da chave: CPF, CNPJ, PHONE, EMAIL ou RANDOM (obrigatorio)
    # @param documento [String, nil] Documento do destinatario
    # @param webhook [String, nil] URL de webhook para notificacoes
    # @param magic_id [String, nil] ID magico para rastreamento
    # @param api_key [String, nil] Chave de API adicional
    # @return [NXGate::PixWithdrawResponse] Resposta do saque
    # @raise [NXGate::Error] Se a requisicao falhar
    def pix_withdraw(valor:, chave_pix:, tipo_chave:, documento: nil, webhook: nil,
                     magic_id: nil, api_key: nil)
      valid_key_types = %w[CPF CNPJ PHONE EMAIL RANDOM]
      unless valid_key_types.include?(tipo_chave.to_s.upcase)
        raise Error.new(
          code: "INVALID_KEY_TYPE",
          title: "Tipo de chave invalido",
          description: "tipo_chave deve ser um de: #{valid_key_types.join(', ')}. Recebido: #{tipo_chave}"
        )
      end

      body = {
        valor: valor,
        chave_pix: chave_pix,
        tipo_chave: tipo_chave.to_s.upcase
      }

      body[:documento] = documento if documento
      body[:webhook] = webhook if webhook
      body[:magic_id] = magic_id if magic_id
      body[:api_key] = api_key if api_key

      data = post("/pix/sacar", body)
      PixWithdrawResponse.from_hash(data)
    end

    # Consulta o saldo da conta.
    #
    # @return [NXGate::BalanceResponse] Saldo disponivel, bloqueado e total
    # @raise [NXGate::Error] Se a requisicao falhar
    def get_balance
      data = get("/v1/balance")
      BalanceResponse.from_hash(data)
    end

    # Consulta uma transacao especifica.
    #
    # @param type [String] Tipo da transacao: "cash-in" ou "cash-out"
    # @param txid [String] ID da transacao
    # @return [NXGate::TransactionResponse] Dados da transacao
    # @raise [NXGate::Error] Se a requisicao falhar
    def get_transaction(type:, txid:)
      path = "/v1/transactions?type=#{uri_encode(type)}&txid=#{uri_encode(txid)}"
      data = get(path)
      TransactionResponse.from_hash(data)
    end

    private

    def get(path)
      request_with_retry(:get, path)
    end

    def post(path, body)
      request_with_retry(:post, path, body)
    end

    def request_with_retry(method, path, body = nil)
      attempts = 0

      loop do
        attempts += 1

        begin
          return execute_request(method, path, body)
        rescue ServiceUnavailableError => e
          raise e if attempts > MAX_RETRIES

          delay = RETRY_BASE_DELAY * (2**(attempts - 1))
          sleep(delay)
        end
      end
    end

    def execute_request(method, path, body = nil)
      uri = URI("#{@base_url}#{path}")
      http = build_http(uri)

      request = build_request(method, uri, body)
      response = http.request(request)

      handle_response(response)
    end

    def build_http(uri)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = (uri.scheme == "https")
      http.open_timeout = @timeout
      http.read_timeout = @timeout
      http
    end

    def build_request(method, uri, body = nil)
      path = uri.request_uri
      json_body = body ? JSON.generate(body) : ""

      request = case method
      when :get
        Net::HTTP::Get.new(path)
      when :post
        req = Net::HTTP::Post.new(path)
        req.body = json_body
        req
      else
        raise ArgumentError, "Metodo HTTP nao suportado: #{method}"
      end

      request["Content-Type"] = "application/json"
      request["Accept"] = "application/json"
      request["Authorization"] = "Bearer #{@token_manager.access_token}"
      request["User-Agent"] = "nxgate-ruby/#{NXGate::VERSION}"

      if @hmac_signer
        hmac_headers = @hmac_signer.sign(
          method: method.to_s.upcase,
          path: uri.path,
          body: json_body
        )
        hmac_headers.each { |key, value| request[key] = value }
      end

      request
    end

    def handle_response(response)
      status = response.code.to_i

      case status
      when 200..299
        parse_success(response)
      when 401
        @token_manager.invalidate!
        error_data = parse_error_body(response.body)
        raise AuthenticationError.new(
          code: error_data[:code],
          title: error_data[:title],
          description: error_data[:description],
          http_status: status
        )
      when 503
        error_data = parse_error_body(response.body)
        raise ServiceUnavailableError.new(
          code: error_data[:code] || "SERVICE_UNAVAILABLE",
          title: error_data[:title] || "Servico indisponivel",
          description: error_data[:description] || "A API esta temporariamente indisponivel",
          http_status: status
        )
      else
        error_data = parse_error_body(response.body)
        raise Error.new(
          code: error_data[:code],
          title: error_data[:title],
          description: error_data[:description],
          http_status: status
        )
      end
    end

    def parse_success(response)
      return {} if response.body.nil? || response.body.empty?

      JSON.parse(response.body)
    rescue JSON::ParserError
      { "raw" => response.body }
    end

    def parse_error_body(body)
      return { code: nil, title: nil, description: nil } if body.nil? || body.empty?

      data = JSON.parse(body)
      {
        code: data["code"] || data["error"],
        title: data["title"] || data["error_description"],
        description: data["description"] || data["message"] || body
      }
    rescue JSON::ParserError
      { code: nil, title: nil, description: body }
    end

    def uri_encode(str)
      URI.encode_www_form_component(str.to_s)
    end
  end
end
