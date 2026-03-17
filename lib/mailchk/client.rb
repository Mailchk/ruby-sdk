module Mailchk
  class Client
    attr_reader :http_client

    def initialize(api_key, base_url: 'https://api.mailchk.io/v1', timeout: 30)
      @http_client = Http::Client.new(api_key, base_url: base_url, timeout: timeout)
    end

    # Validate a single email address
    def validate(email)
      validate_email_parameter(email)
      
      response = http_client.post('/check', { email: normalize_email(email) })
      ValidationResult.from_hash(response)
    end

    # Validate multiple email addresses (up to 100)
    def validate_bulk(emails)
      validate_bulk_parameters(emails)
      
      normalized_emails = emails.map { |email| normalize_email(email) }
      response = http_client.post('/check/bulk', { emails: normalized_emails })
      BulkValidationResult.from_hash(response)
    end

    # Get API usage information
    def usage
      response = http_client.get('/usage')
      UsageInfo.from_hash(response)
    end

    # Convenience methods for quick checks
    def valid?(email)
      validate(email).valid
    end

    def disposable?(email)
      validate(email).disposable?
    end

    def safe?(email)
      validate(email).safe?
    end

    def high_risk?(email)
      validate(email).high_risk?
    end

    def risk_score(email)
      validate(email).risk_score
    end

    def deliverability_score(email)
      validate(email).deliverability_score
    end

    def deliverable?(email, threshold = 50)
      validate(email).deliverable?(threshold)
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
      # Basic email format validation
      email =~ /\A[^@\s]+@[^@\s]+\.[^@\s]+\z/
    end
  end
end