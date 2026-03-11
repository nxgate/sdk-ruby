# frozen_string_literal: true

require_relative "lib/nxgate"

Gem::Specification.new do |spec|
  spec.name          = "nxgate"
  spec.version       = NXGate::VERSION
  spec.authors       = ["NXGATE"]
  spec.email         = ["dev@nxgate.com.br"]

  spec.summary       = "SDK oficial NXGATE para operacoes PIX"
  spec.description   = "SDK Ruby para integracao com a API NXGATE PIX. " \
                        "Suporta geracao de cobranças (cash-in), saques (cash-out), " \
                        "consulta de saldo, transacoes e webhooks. " \
                        "Inclui autenticacao OAuth2, assinatura HMAC e retentativas automaticas."
  spec.homepage      = "https://github.com/nxgate/nxgate-sdk-ruby"
  spec.license       = "MIT"

  spec.required_ruby_version = ">= 3.0.0"

  spec.metadata["homepage_uri"]    = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["changelog_uri"]   = "#{spec.homepage}/blob/main/CHANGELOG.md"
  spec.metadata["bug_tracker_uri"] = "#{spec.homepage}/issues"

  spec.files = Dir[
    "lib/**/*.rb",
    "LICENSE",
    "README.md"
  ]

  spec.require_paths = ["lib"]

  # Zero external dependencies - only Ruby stdlib
end
