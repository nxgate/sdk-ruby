# frozen_string_literal: true

require_relative "nxgate/error"
require_relative "nxgate/types"
require_relative "nxgate/hmac_signer"
require_relative "nxgate/token_manager"
require_relative "nxgate/webhook"
require_relative "nxgate/client"

# SDK oficial NXGATE para operacoes PIX.
#
# Oferece integracoes completas para:
# - Gerar cobranças PIX (cash-in) com QR Code
# - Realizar saques PIX (cash-out)
# - Consultar saldo
# - Consultar transacoes
# - Receber e processar webhooks
#
# @example
#   require 'nxgate'
#
#   client = NXGate::Client.new(
#     client_id: 'nxgate_xxx',
#     client_secret: 'secret'
#   )
#
#   charge = client.pix_generate(
#     valor: 100.00,
#     nome_pagador: 'Joao da Silva',
#     documento_pagador: '12345678901'
#   )
#
module NXGate
  VERSION = "1.0.0"
end
