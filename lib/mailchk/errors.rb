module Mailchk
  # Base exception class for all Mailchk errors
  class Error < StandardError
    attr_reader :status_code, :response

    def initialize(message, status_code: nil, response: nil)
      super(message)
      @status_code = status_code
      @response = response
    end
  end

  # Authentication failed - invalid API key
  class AuthenticationError < Error; end

  # Rate limit exceeded
  class RateLimitError < Error
    attr_reader :retry_after

    def initialize(message, retry_after: nil, **kwargs)
      super(message, **kwargs)
      @retry_after = retry_after
    end
  end

  # Request validation failed
  class ValidationError < Error; end

  # Server error (5xx)
  class ServerError < Error; end

  # Network/connection error
  class ConnectionError < Error; end

  # Timeout error
  class TimeoutError < Error; end

  # Invalid configuration
  class ConfigurationError < Error; end
end