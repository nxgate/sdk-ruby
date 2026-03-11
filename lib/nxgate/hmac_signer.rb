# frozen_string_literal: true

require "openssl"
require "base64"
require "securerandom"
require "time"

module NXGate
  # Responsavel por gerar assinaturas HMAC-SHA256 para requisicoes autenticadas.
  #
  # O payload assinado segue o formato:
  #   "METHOD\nPATH\nTIMESTAMP\nNONCE\nBODY"
  #
  # Headers gerados:
  #   X-Client-ID       - Identificador do cliente
  #   X-HMAC-Signature  - Assinatura HMAC-SHA256 em Base64
  #   X-HMAC-Timestamp  - Timestamp ISO 8601
  #   X-HMAC-Nonce      - String unica por requisicao
  class HmacSigner
    # @param client_id [String] ID do cliente NXGATE
    # @param hmac_secret [String] Chave secreta para HMAC
    def initialize(client_id:, hmac_secret:)
      @client_id = client_id
      @hmac_secret = hmac_secret
    end

    # Gera os headers de assinatura HMAC para uma requisicao.
    #
    # @param method [String] Metodo HTTP (GET, POST, etc.)
    # @param path [String] Caminho da requisicao (ex.: "/pix/gerar")
    # @param body [String] Corpo da requisicao (string vazia para GET)
    # @return [Hash] Headers de assinatura
    def sign(method:, path:, body: "")
      timestamp = Time.now.utc.iso8601
      nonce = SecureRandom.uuid

      payload = "#{method.upcase}\n#{path}\n#{timestamp}\n#{nonce}\n#{body}"

      digest = OpenSSL::Digest.new("SHA256")
      hmac = OpenSSL::HMAC.digest(digest, @hmac_secret, payload)
      signature = Base64.strict_encode64(hmac)

      {
        "X-Client-ID" => @client_id,
        "X-HMAC-Signature" => signature,
        "X-HMAC-Timestamp" => timestamp,
        "X-HMAC-Nonce" => nonce
      }
    end

    # Verifica se uma assinatura HMAC recebida e valida.
    # Util para validar webhooks assinados.
    #
    # @param method [String] Metodo HTTP
    # @param path [String] Caminho da requisicao
    # @param timestamp [String] Timestamp ISO 8601 recebido
    # @param nonce [String] Nonce recebido
    # @param body [String] Corpo da requisicao
    # @param signature [String] Assinatura Base64 recebida
    # @return [Boolean] true se a assinatura e valida
    def verify(method:, path:, timestamp:, nonce:, body:, signature:)
      payload = "#{method.upcase}\n#{path}\n#{timestamp}\n#{nonce}\n#{body}"

      digest = OpenSSL::Digest.new("SHA256")
      hmac = OpenSSL::HMAC.digest(digest, @hmac_secret, payload)
      expected = Base64.strict_encode64(hmac)

      secure_compare(expected, signature)
    end

    private

    # Comparacao em tempo constante para evitar timing attacks.
    def secure_compare(a, b)
      return false unless a.bytesize == b.bytesize

      result = 0
      a.bytes.zip(b.bytes) { |x, y| result |= x ^ y }
      result.zero?
    end
  end
end
