module Mailchk
  class Client
    attr_reader :http_client

    def initialize(api_key, base_url: 'https://api.mailchk.io/v1', timeout: 30)
      @http_client = Http::Client.new(api_key, base_url: base_url, timeout: timeout)
    end

    # Validate a single email address synchronously.
    # Returns a ValidationResult.
    def validate(email)
      validate_email_parameter(email)
      normalized = normalize_email(email)
      response = http_client.get('/check', { email: normalized })
      ValidationResult.from_hash(response)
    end

    # Validate a single email address asynchronously.
    # Returns a Thread; call .value on it to block and retrieve the ValidationResult
    # (or re-raise any exception thrown during validation).
    def validate_async(email)
      Thread.new { validate(email) }
    end

    # Validate multiple email addresses synchronously (max 100).
    # Returns a BulkValidationResult.
    def validate_bulk(emails)
      validate_bulk_parameters(emails)
      normalized_emails = emails.map { |e| normalize_email(e) }
      response = http_client.post('/check/bulk', { emails: normalized_emails })
      BulkValidationResult.from_hash(response)
    end

    # Validate multiple email addresses asynchronously.
    # Returns a Thread; call .value to block and retrieve the BulkValidationResult.
    def validate_bulk_async(emails)
      Thread.new { validate_bulk(emails) }
    end

    # -----------------------------------------------------------------
    # Spec-required helper methods (each calls validate internally)
    # -----------------------------------------------------------------

    def is_valid(email)
      validate(email).valid
    end

    def is_disposable(email)
      validate(email).disposable
    end

    def get_risk_score(email)
      validate(email).risk_score
    end

    def get_deliverability_score(email)
      validate(email).deliverability_score
    end

    # -----------------------------------------------------------------
    # Ruby-idiomatic aliases
    # -----------------------------------------------------------------

    def valid?(email)
      is_valid(email)
    end

    def disposable?(email)
      is_disposable(email)
    end

    def safe?(email)
      validate(email).is_safe
    end

    def high_risk?(email)
      validate(email).is_high_risk
    end

    def risk_score(email)
      get_risk_score(email)
    end

    def deliverability_score(email)
      get_deliverability_score(email)
    end

    def deliverable?(email, threshold = 50)
      validate(email).is_deliverable(threshold)
    end

    private

    def validate_email_parameter(email)
      raise ArgumentError, "Email cannot be nil" if email.nil?
      raise ArgumentError, "Email cannot be empty" if email.to_s.strip.empty?

      normalized = normalize_email(email)
      unless valid_email_format?(normalized)
        raise ArgumentError, "Invalid email format: #{email}"
      end
    end

    def validate_bulk_parameters(emails)
      raise ArgumentError, "Emails cannot be nil" if emails.nil?
      raise ArgumentError, "Emails array cannot be empty" if emails.empty?
      raise ArgumentError, "Too many emails (max 100)" if emails.length > 100

      emails.each_with_index do |email, index|
        begin
          validate_email_parameter(email)
        rescue ArgumentError => e
          raise ArgumentError, "Invalid email at index #{index}: #{e.message}"
        end
      end
    end

    def normalize_email(email)
      email.to_s.strip.downcase
    end

    def valid_email_format?(email)
      email =~ /\A[^\s@]+@[^\s@]+\.[^\s@]+\z/
    end
  end
end
