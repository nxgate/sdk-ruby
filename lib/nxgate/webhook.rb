# frozen_string_literal: true

require "json"

module NXGate
  # Parser de eventos de webhook da NXGATE.
  #
  # Suporta eventos de cash-in (QR Code) e cash-out (saque PIX).
  #
  # Tipos de evento cash-in:
  #   - QR_CODE_COPY_AND_PASTE_PAID     - Pagamento confirmado
  #   - QR_CODE_COPY_AND_PASTE_REFUNDED - Pagamento reembolsado
  #
  # Tipos de evento cash-out:
  #   - PIX_CASHOUT_SUCCESS  - Saque realizado com sucesso
  #   - PIX_CASHOUT_ERROR    - Erro no saque
  #   - PIX_CASHOUT_REFUNDED - Saque reembolsado
  module Webhook
    CASH_IN_TYPES = %w[
      QR_CODE_COPY_AND_PASTE_PAID
      QR_CODE_COPY_AND_PASTE_REFUNDED
    ].freeze

    CASH_OUT_TYPES = %w[
      PIX_CASHOUT_SUCCESS
      PIX_CASHOUT_ERROR
      PIX_CASHOUT_REFUNDED
    ].freeze

    ALL_TYPES = (CASH_IN_TYPES + CASH_OUT_TYPES).freeze

    class << self
      # Faz o parse de um payload de webhook.
      #
      # @param payload [String, Hash] Payload JSON (string) ou Hash ja parseado
      # @return [NXGate::WebhookEvent] Evento parseado
      # @raise [NXGate::Error] Se o payload for invalido
      def parse(payload)
        data = normalize_payload(payload)
        event_type = data["type"]

        unless event_type && ALL_TYPES.include?(event_type)
          raise Error.new(
            code: "INVALID_WEBHOOK",
            title: "Webhook invalido",
            description: "Tipo de evento desconhecido: #{event_type.inspect}"
          )
        end

        if CASH_IN_TYPES.include?(event_type)
          parse_cash_in(event_type, data)
        else
          parse_cash_out(event_type, data)
        end
      end

      # Verifica se um tipo de evento e valido.
      #
      # @param type [String] Tipo do evento
      # @return [Boolean]
      def valid_type?(type)
        ALL_TYPES.include?(type)
      end

      private

      def normalize_payload(payload)
        case payload
        when String
          JSON.parse(payload)
        when Hash
          payload.transform_keys(&:to_s)
        else
          raise Error.new(
            code: "INVALID_PAYLOAD",
            title: "Payload invalido",
            description: "Esperado String ou Hash, recebido #{payload.class}"
          )
        end
      rescue JSON::ParserError => e
        raise Error.new(
          code: "INVALID_JSON",
          title: "JSON invalido",
          description: "Erro ao parsear JSON do webhook: #{e.message}"
        )
      end

      def parse_cash_in(event_type, raw)
        event_data = raw["data"] || {}
        event_data = event_data.transform_keys(&:to_s) if event_data.is_a?(Hash)

        WebhookEvent.new(
          type: event_type,
          data: {
            amount: event_data["amount"],
            status: event_data["status"],
            worked: event_data["worked"],
            tag: event_data["tag"],
            tx_id: event_data["tx_id"],
            end_to_end: event_data["end_to_end"]
          },
          raw: raw
        )
      end

      def parse_cash_out(event_type, raw)
        WebhookEvent.new(
          type: event_type,
          data: {
            amount: raw["amount"],
            status: raw["status"],
            worked: raw["worked"],
            id_transaction: raw["idTransaction"],
            key: raw["key"]
          },
          raw: raw
        )
      end
    end
  end
end
