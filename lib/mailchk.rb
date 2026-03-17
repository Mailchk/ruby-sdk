require_relative 'mailchk/version'
require_relative 'mailchk/errors'
require_relative 'mailchk/models'
require_relative 'mailchk/http/client'
require_relative 'mailchk/client'

# Rails integration
if defined?(Rails)
  require_relative 'mailchk/rails'
end

module Mailchk
  class << self
    attr_accessor :api_key, :base_url, :timeout

    def configure
      yield(self)
    end

    def client
      @client ||= Client.new(api_key, base_url: base_url, timeout: timeout)
    end

    def reset_client!
      @client = nil
    end
  end

  # Set defaults
  self.base_url = 'https://api.mailchk.io/v1'
  self.timeout = 30
end