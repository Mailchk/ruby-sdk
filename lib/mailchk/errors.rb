module Mailchk
  # Base exception class for all Mailchk errors
  class MailchkException < StandardError
    attr_reader :status_code, :response

    def initialize(message, status_code: nil, response: nil)
      super(message)
      @status_code = status_code
      @response = response
    end
  end

  # Authentication failed - invalid API key (401)
  class AuthenticationException < MailchkException; end

  # Rate limit exceeded (429)
  class RateLimitException < MailchkException
    attr_reader :retry_after

    def initialize(message, retry_after: nil, **kwargs)
      super(message, **kwargs)
      @retry_after = retry_after
    end
  end

  # Request validation failed (400) - includes parsed message and code from response body
  class ValidationException < MailchkException
    attr_reader :code

    def initialize(message, code: nil, **kwargs)
      super(message, **kwargs)
      @code = code
    end
  end

  # Server error (5xx)
  class ApiException < MailchkException; end

  # Network/connection error
  class ConnectionError < MailchkException; end

  # Timeout error
  class TimeoutError < MailchkException; end

  # Invalid configuration
  class ConfigurationError < MailchkException; end

  # Backward-compatible aliases
  Error            = MailchkException
  MailchkError     = MailchkException
  AuthenticationError = AuthenticationException
  RateLimitError   = RateLimitException
  ValidationError  = ValidationException
  ServerError      = ApiException
end
