# frozen_string_literal: true

module NXGate
  # Resposta de autenticacao OAuth2.
  TokenResponse = Struct.new(
    :access_token,
    :token_type,
    :expires_in,
    keyword_init: true
  )

  # Resposta de geracao de cobranca PIX (cash-in).
  PixChargeResponse = Struct.new(
    :status,
    :message,
    :payment_code,
    :id_transaction,
    :payment_code_base64,
    keyword_init: true
  ) do
    def self.from_hash(hash)
      new(
        status: hash["status"],
        message: hash["message"],
        payment_code: hash["paymentCode"],
        id_transaction: hash["idTransaction"],
        payment_code_base64: hash["paymentCodeBase64"]
      )
    end
  end

  # Resposta de saque PIX (cash-out).
  PixWithdrawResponse = Struct.new(
    :status,
    :message,
    :internal_reference,
    keyword_init: true
  ) do
    def self.from_hash(hash)
      new(
        status: hash["status"],
        message: hash["message"],
        internal_reference: hash["internalreference"]
      )
    end
  end

  # Resposta de consulta de saldo.
  BalanceResponse = Struct.new(
    :balance,
    :blocked,
    :available,
    keyword_init: true
  ) do
    def self.from_hash(hash)
      new(
        balance: hash["balance"],
        blocked: hash["blocked"],
        available: hash["available"]
      )
    end
  end

  # Resposta de consulta de transacao.
  TransactionResponse = Struct.new(
    :id_transaction,
    :status,
    :amount,
    :paid_at,
    :end_to_end,
    :raw,
    keyword_init: true
  ) do
    def self.from_hash(hash)
      new(
        id_transaction: hash["idTransaction"],
        status: hash["status"],
        amount: hash["amount"],
        paid_at: hash["paidAt"],
        end_to_end: hash["endToEnd"],
        raw: hash
      )
    end
  end

  # Evento de webhook recebido.
  WebhookEvent = Struct.new(
    :type,
    :data,
    :raw,
    keyword_init: true
  ) do
    # Retorna true se o evento e de cash-in (QR Code).
    def cash_in?
      type&.start_with?("QR_CODE_")
    end

    # Retorna true se o evento e de cash-out (saque).
    def cash_out?
      type&.start_with?("PIX_CASHOUT_")
    end

    # Retorna true se o pagamento foi confirmado com sucesso.
    def success?
      type == "QR_CODE_COPY_AND_PASTE_PAID" || type == "PIX_CASHOUT_SUCCESS"
    end

    # Retorna true se houve reembolso.
    def refunded?
      type == "QR_CODE_COPY_AND_PASTE_REFUNDED" || type == "PIX_CASHOUT_REFUNDED"
    end

    # Retorna true se houve erro (apenas cash-out).
    def error?
      type == "PIX_CASHOUT_ERROR"
    end
  end

  # Dados de split de pagamento.
  SplitUser = Struct.new(
    :username,
    :percentage,
    keyword_init: true
  ) do
    def to_h
      { "username" => username, "percentage" => percentage }
    end
  end
end
