require 'spec_helper'

RSpec.describe 'API Integration', :vcr do
  let(:api_key) { ENV['MAILCHK_API_KEY'] || 'test_api_key' }
  let(:client) { Mailchk::Client.new(api_key) }

  before do
    # Configure for test API endpoint if available
    if ENV['MAILCHK_TEST_API_URL']
      client = Mailchk::Client.new(api_key, base_url: ENV['MAILCHK_TEST_API_URL'])
    end
  end

  describe 'email validation' do
    it 'validates a valid email', vcr: { cassette_name: 'validate_valid_email' } do
      # Mock the API response for testing
      stub_request(:post, "#{client.http_client.base_url}/check")
        .with(body: { email: 'test@example.com' }.to_json)
        .to_return(
          status: 200,
          body: {
            email: 'test@example.com',
            domain: 'example.com',
            valid: true,
            disposable: false,
            scam_domain: false,
            mx_exists: true,
            mx_records: [
              { exchange: 'mail.example.com', priority: 10 }
            ],
            blacklisted_mx: false,
            free_email: false,
            did_you_mean: nil,
            risk_score: 'low',
            risk_factors: [],
            reason: nil,
            email_provider: 'Example Corp',
            deliverability_score: 85,
            spf: 'pass',
            dmarc: 'pass',
            normalized_email: 'test@example.com',
            is_aliased: false,
            alias_type: nil
          }.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )

      result = client.validate('test@example.com')

      expect(result).to be_a(Mailchk::ValidationResult)
      expect(result.email).to eq('test@example.com')
      expect(result.valid).to be true
      expect(result.disposable?).to be false
      expect(result.safe?).to be true
    end

    it 'validates a disposable email', vcr: { cassette_name: 'validate_disposable_email' } do
      stub_request(:post, "#{client.http_client.base_url}/check")
        .with(body: { email: 'test@tempmail.com' }.to_json)
        .to_return(
          status: 200,
          body: {
            email: 'test@tempmail.com',
            domain: 'tempmail.com',
            valid: true,
            disposable: true,
            scam_domain: false,
            risk_score: 'medium',
            deliverability_score: 60
          }.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )

      result = client.validate('test@tempmail.com')

      expect(result.valid).to be true
      expect(result.disposable?).to be true
      expect(result.safe?).to be false  # Safe should be false for disposable emails
    end

    it 'validates an invalid email', vcr: { cassette_name: 'validate_invalid_email' } do
      stub_request(:post, "#{client.http_client.base_url}/check")
        .with(body: { email: 'invalid@nonexistentdomain12345.com' }.to_json)
        .to_return(
          status: 200,
          body: {
            email: 'invalid@nonexistentdomain12345.com',
            domain: 'nonexistentdomain12345.com',
            valid: false,
            disposable: false,
            scam_domain: false,
            mx_exists: false,
            reason: 'No MX record found',
            risk_score: 'high',
            deliverability_score: 0
          }.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )

      result = client.validate('invalid@nonexistentdomain12345.com')

      expect(result.valid).to be false
      expect(result.mx_exists).to be false
      expect(result.reason).to eq('No MX record found')
    end
  end

  describe 'bulk validation' do
    it 'validates multiple emails', vcr: { cassette_name: 'validate_bulk_emails' } do
      emails = ['valid@example.com', 'test@tempmail.com', 'invalid@']

      stub_request(:post, "#{client.http_client.base_url}/check/bulk")
        .with(body: { emails: emails }.to_json)
        .to_return(
          status: 200,
          body: {
            total: 3,
            valid: 2,
            invalid: 1,
            disposable: 1,
            results: [
              {
                email: 'valid@example.com',
                valid: true,
                disposable: false,
                risk_score: 'low'
              },
              {
                email: 'test@tempmail.com',
                valid: true,
                disposable: true,
                risk_score: 'medium'
              },
              {
                email: 'invalid@',
                valid: false,
                disposable: false,
                risk_score: 'high'
              }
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

      # Test filtering methods
      expect(result.valid_emails).to have(2).items
      expect(result.disposable_emails).to have(1).item
      expect(result.safe_emails).to have(1).item
    end
  end

  describe 'usage information' do
    it 'retrieves usage information', vcr: { cassette_name: 'get_usage_info' } do
      stub_request(:get, "#{client.http_client.base_url}/usage")
        .to_return(
          status: 200,
          body: {
            plan: 'pro',
            used: 150,
            limit: 1000,
            remaining: 850,
            reset_date: '2024-12-01T00:00:00'
          }.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )

      result = client.usage

      expect(result).to be_a(Mailchk::UsageInfo)
      expect(result.plan).to eq('pro')
      expect(result.used).to eq(150)
      expect(result.limit).to eq(1000)
      expect(result.remaining).to eq(850)
      expect(result.percentage_used).to eq(15.0)
    end
  end

  describe 'error handling' do
    it 'handles authentication errors', vcr: { cassette_name: 'auth_error' } do
      invalid_client = Mailchk::Client.new('invalid_key')

      stub_request(:post, "#{invalid_client.http_client.base_url}/check")
        .to_return(
          status: 401,
          body: { error: 'Invalid API key' }.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )

      expect {
        invalid_client.validate('test@example.com')
      }.to raise_error(Mailchk::AuthenticationError)
    end

    it 'handles rate limiting', vcr: { cassette_name: 'rate_limit_error' } do
      stub_request(:post, "#{client.http_client.base_url}/check")
        .to_return(
          status: 429,
          body: { error: 'Rate limit exceeded' }.to_json,
          headers: {
            'Content-Type' => 'application/json',
            'Retry-After' => '60'
          }
        )

      expect {
        client.validate('test@example.com')
      }.to raise_error(Mailchk::RateLimitError) do |error|
        expect(error.retry_after).to eq(60)
      end
    end

    it 'handles validation errors', vcr: { cassette_name: 'validation_error' } do
      stub_request(:post, "#{client.http_client.base_url}/check")
        .to_return(
          status: 400,
          body: { error: 'Invalid email format' }.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )

      expect {
        client.validate('clearly-not-an-email')
      }.to raise_error(Mailchk::ValidationError)
    end

    it 'handles server errors', vcr: { cassette_name: 'server_error' } do
      stub_request(:post, "#{client.http_client.base_url}/check")
        .to_return(status: 500)

      expect {
        client.validate('test@example.com')
      }.to raise_error(Mailchk::ServerError)
    end
  end

  describe 'convenience methods' do
    before do
      stub_request(:post, "#{client.http_client.base_url}/check")
        .to_return(
          status: 200,
          body: {
            email: 'test@example.com',
            valid: true,
            disposable: false,
            risk_score: 'low',
            deliverability_score: 85
          }.to_json
        )
    end

    it 'provides quick validation methods', vcr: { cassette_name: 'convenience_methods' } do
      expect(client.valid?('test@example.com')).to be true
      expect(client.disposable?('test@example.com')).to be false
      expect(client.safe?('test@example.com')).to be true
      expect(client.high_risk?('test@example.com')).to be false
      expect(client.risk_score('test@example.com')).to eq('low')
      expect(client.deliverability_score('test@example.com')).to eq(85)
      expect(client.deliverable?('test@example.com')).to be true
    end
  end
end