require 'spec_helper'

RSpec.describe 'API Integration' do
  let(:api_key) { ENV['MAILCHK_API_KEY'] || 'test_api_key' }
  let(:base_url) { 'https://api.mailchk.io/v1' }
  let(:client) { Mailchk::Client.new(api_key) }

  # -----------------------------------------------------------------------
  # Single email validation
  # -----------------------------------------------------------------------
  describe 'single email validation' do
    it 'validates a valid email' do
      stub_request(:get, "#{base_url}/check")
        .with(query: { 'email' => 'test@example.com' })
        .to_return(
          status: 200,
          body: {
            email:               'test@example.com',
            domain:              'example.com',
            valid:               true,
            disposable:          false,
            scam_domain:         false,
            mx_exists:           true,
            mx_records:          [{ exchange: 'mail.example.com', priority: 10 }],
            blacklisted_mx:      false,
            free_email:          false,
            did_you_mean:        nil,
            risk_score:          'low',
            risk_factors:        [],
            reason:              nil,
            email_provider:      'Example Corp',
            deliverability_score: 85,
            spf:                 'pass',
            dmarc:               'pass',
            normalized_email:    'test@example.com',
            is_aliased:          false,
            alias_type:          nil
          }.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )

      result = client.validate('test@example.com')

      expect(result).to be_a(Mailchk::ValidationResult)
      expect(result.email).to eq('test@example.com')
      expect(result.valid).to be true
      expect(result.disposable?).to be false
      expect(result.is_safe).to be true
      expect(result.is_high_risk).to be false
      expect(result.has_valid_auth).to be true
      expect(result.is_deliverable).to be true
    end

    it 'validates a disposable email' do
      stub_request(:get, "#{base_url}/check")
        .with(query: { 'email' => 'test@tempmail.com' })
        .to_return(
          status: 200,
          body: {
            email:               'test@tempmail.com',
            domain:              'tempmail.com',
            valid:               true,
            disposable:          true,
            scam_domain:         false,
            mx_exists:           true,
            risk_score:          'medium',
            risk_factors:        ['disposable_domain'],
            deliverability_score: 60,
            spf:                 'pass',
            dmarc:               'none',
            normalized_email:    'test@tempmail.com',
            is_aliased:          false,
            alias_type:          nil
          }.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )

      result = client.validate('test@tempmail.com')

      expect(result.valid).to be true
      expect(result.disposable?).to be true
      expect(result.is_safe).to be true      # valid + medium → safe
      expect(result.is_high_risk).to be false
      expect(result.has_valid_auth).to be false  # dmarc = none
    end

    it 'validates an invalid email (no MX)' do
      stub_request(:get, "#{base_url}/check")
        .with(query: { 'email' => 'invalid@nonexistentdomain12345.com' })
        .to_return(
          status: 200,
          body: {
            email:               'invalid@nonexistentdomain12345.com',
            domain:              'nonexistentdomain12345.com',
            valid:               false,
            disposable:          false,
            scam_domain:         false,
            mx_exists:           false,
            reason:              'No MX record found',
            risk_score:          'high',
            deliverability_score: 0,
            spf:                 'fail',
            dmarc:               'fail',
            normalized_email:    'invalid@nonexistentdomain12345.com',
            is_aliased:          false,
            alias_type:          nil
          }.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )

      result = client.validate('invalid@nonexistentdomain12345.com')

      expect(result.valid).to be false
      expect(result.mx_exists).to be false
      expect(result.reason).to eq('No MX record found')
      expect(result.is_safe).to be false
      expect(result.is_high_risk).to be true
      expect(result.is_deliverable).to be false
    end
  end

  # -----------------------------------------------------------------------
  # Bulk validation — results-only response shape
  # -----------------------------------------------------------------------
  describe 'bulk validation' do
    it 'validates multiple emails and derives counts from results' do
      emails = ['valid@example.com', 'test@tempmail.com', 'bad@nowhere.invalid']

      stub_request(:post, "#{base_url}/check/bulk")
        .with(body: { emails: emails }.to_json)
        .to_return(
          status: 200,
          body: {
            results: [
              { email: 'valid@example.com',     valid: true,  disposable: false, risk_score: 'low' },
              { email: 'test@tempmail.com',      valid: true,  disposable: true,  risk_score: 'medium' },
              { email: 'bad@nowhere.invalid',    valid: false, disposable: false, risk_score: 'high' }
            ]
          }.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )

      result = client.validate_bulk(emails)

      expect(result).to be_a(Mailchk::BulkValidationResult)
      expect(result.total).to eq(3)
      expect(result.valid).to eq(2)
      expect(result.invalid).to eq(1)
      expect(result.disposable).to eq(1)
      expect(result.results).to have(3).items

      expect(result.valid_emails).to have(2).items
      expect(result.disposable_emails).to have(1).item
      expect(result.high_risk_emails).to have(1).item

      expect(result.get_valid_percentage).to eq(66.67)
      expect(result.get_disposable_percentage).to eq(33.33)
    end
  end

  # -----------------------------------------------------------------------
  # Async validation
  # -----------------------------------------------------------------------
  describe 'async validation' do
    it 'validate_async returns a Thread that resolves to a ValidationResult' do
      stub_request(:get, "#{base_url}/check")
        .with(query: { 'email' => 'async@example.com' })
        .to_return(
          status: 200,
          body: { email: 'async@example.com', valid: true, disposable: false, risk_score: 'low', deliverability_score: 90 }.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )

      thread = client.validate_async('async@example.com')
      expect(thread).to be_a(Thread)

      result = thread.value
      expect(result).to be_a(Mailchk::ValidationResult)
      expect(result.email).to eq('async@example.com')
    end

    it 'validate_bulk_async returns a Thread that resolves to a BulkValidationResult' do
      stub_request(:post, "#{base_url}/check/bulk")
        .with(body: { emails: ['a@example.com', 'b@example.com'] }.to_json)
        .to_return(
          status: 200,
          body: {
            results: [
              { email: 'a@example.com', valid: true,  disposable: false, risk_score: 'low' },
              { email: 'b@example.com', valid: false, disposable: false, risk_score: 'high' }
            ]
          }.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )

      thread = client.validate_bulk_async(['a@example.com', 'b@example.com'])
      result = thread.value

      expect(result).to be_a(Mailchk::BulkValidationResult)
      expect(result.total).to eq(2)
    end
  end

  # -----------------------------------------------------------------------
  # Error handling
  # -----------------------------------------------------------------------
  describe 'error handling' do
    it 'raises AuthenticationException on 401' do
      invalid_client = Mailchk::Client.new('invalid_key')

      stub_request(:get, "#{base_url}/check")
        .with(query: { 'email' => 'test@example.com' })
        .to_return(
          status: 401,
          body: { error: 'Invalid API key' }.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )

      expect { invalid_client.validate('test@example.com') }
        .to raise_error(Mailchk::AuthenticationException)
    end

    it 'raises RateLimitException on 429 with retry_after' do
      stub_request(:get, "#{base_url}/check")
        .with(query: { 'email' => 'test@example.com' })
        .to_return(
          status: 429,
          body: { error: 'Rate limit exceeded' }.to_json,
          headers: { 'Content-Type' => 'application/json', 'Retry-After' => '60' }
        )

      expect { client.validate('test@example.com') }
        .to raise_error(Mailchk::RateLimitException) do |error|
          expect(error.retry_after).to eq(60)
        end
    end

    it 'raises ValidationException on 400 with message and code' do
      stub_request(:get, "#{base_url}/check")
        .with(query: { 'email' => 'test@example.com' })
        .to_return(
          status: 400,
          body: { message: 'Invalid email format', code: 'INVALID_EMAIL' }.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )

      expect { client.validate('test@example.com') }
        .to raise_error(Mailchk::ValidationException) do |error|
          expect(error.message).to eq('Invalid email format')
          expect(error.code).to eq('INVALID_EMAIL')
        end
    end

    it 'raises ApiException on 500' do
      stub_request(:get, "#{base_url}/check")
        .with(query: { 'email' => 'test@example.com' })
        .to_return(status: 500, body: '')

      expect { client.validate('test@example.com') }
        .to raise_error(Mailchk::ApiException)
    end

    it 'all exceptions inherit from MailchkException' do
      [
        Mailchk::AuthenticationException,
        Mailchk::RateLimitException,
        Mailchk::ValidationException,
        Mailchk::ApiException,
        Mailchk::ConfigurationError
      ].each do |klass|
        expect(klass.ancestors).to include(Mailchk::MailchkException)
      end
    end
  end

  # -----------------------------------------------------------------------
  # Helper methods
  # -----------------------------------------------------------------------
  describe 'helper methods' do
    let(:validation_response) do
      {
        email:               'test@example.com',
        valid:               true,
        disposable:          false,
        risk_score:          'low',
        deliverability_score: 85,
        spf:                 'pass',
        dmarc:               'pass'
      }
    end

    before do
      stub_request(:get, "#{base_url}/check")
        .with(query: { 'email' => 'test@example.com' })
        .to_return(
          status: 200,
          body: validation_response.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )
    end

    it '#is_valid returns bool' do
      expect(client.is_valid('test@example.com')).to be true
    end

    it '#is_disposable returns bool' do
      expect(client.is_disposable('test@example.com')).to be false
    end

    it '#get_risk_score returns string' do
      expect(client.get_risk_score('test@example.com')).to eq('low')
    end

    it '#get_deliverability_score returns integer' do
      expect(client.get_deliverability_score('test@example.com')).to eq(85)
    end
  end
end
