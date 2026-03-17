require 'spec_helper'

RSpec.describe Mailchk::Client do
  let(:api_key) { 'test_api_key' }
  let(:client) { described_class.new(api_key) }

  describe '#initialize' do
    it 'creates a client with valid API key' do
      expect(client).to be_a(Mailchk::Client)
    end

    it 'raises error with nil API key' do
      expect {
        described_class.new(nil)
      }.to raise_error(Mailchk::ConfigurationError)
    end

    it 'raises error with empty API key' do
      expect {
        described_class.new('')
      }.to raise_error(Mailchk::ConfigurationError)
    end

    it 'accepts custom base URL' do
      custom_client = described_class.new(api_key, base_url: 'https://custom.api.com')
      expect(custom_client.http_client.base_url).to eq('https://custom.api.com')
    end

    it 'accepts custom timeout' do
      custom_client = described_class.new(api_key, timeout: 60)
      expect(custom_client.http_client.timeout).to eq(60)
    end
  end

  describe '#validate' do
    let(:valid_response) do
      {
        'email' => 'test@example.com',
        'domain' => 'example.com',
        'valid' => true,
        'disposable' => false,
        'risk_score' => 'low'
      }
    end

    before do
      stub_request(:post, "#{client.http_client.base_url}/check")
        .with(
          body: { email: 'test@example.com' }.to_json,
          headers: {
            'Authorization' => "Bearer #{api_key}",
            'Content-Type' => 'application/json'
          }
        )
        .to_return(
          status: 200,
          body: valid_response.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )
    end

    it 'validates email successfully' do
      result = client.validate('test@example.com')
      
      expect(result).to be_a(Mailchk::ValidationResult)
      expect(result.email).to eq('test@example.com')
      expect(result.valid).to be true
      expect(result.disposable?).to be false
    end

    it 'normalizes email before validation' do
      stub_request(:post, "#{client.http_client.base_url}/check")
        .with(body: { email: 'test@example.com' }.to_json)
        .to_return(status: 200, body: valid_response.to_json)

      client.validate('  TEST@EXAMPLE.COM  ')
      expect(WebMock).to have_requested(:post, "#{client.http_client.base_url}/check")
        .with(body: { email: 'test@example.com' }.to_json)
    end

    it 'raises error for nil email' do
      expect {
        client.validate(nil)
      }.to raise_error(ArgumentError, /Email cannot be nil/)
    end

    it 'raises error for empty email' do
      expect {
        client.validate('')
      }.to raise_error(ArgumentError, /Email cannot be empty/)
    end

    it 'raises error for invalid email format' do
      expect {
        client.validate('invalid-email')
      }.to raise_error(ArgumentError, /Invalid email format/)
    end
  end

  describe '#validate_bulk' do
    let(:bulk_response) do
      {
        'total' => 2,
        'valid' => 1,
        'invalid' => 1,
        'disposable' => 0,
        'results' => [
          {
            'email' => 'valid@example.com',
            'valid' => true,
            'disposable' => false
          },
          {
            'email' => 'invalid@',
            'valid' => false,
            'disposable' => false
          }
        ]
      }
    end

    before do
      stub_request(:post, "#{client.http_client.base_url}/check/bulk")
        .with(
          body: { emails: ['valid@example.com', 'invalid@'] }.to_json
        )
        .to_return(
          status: 200,
          body: bulk_response.to_json
        )
    end

    it 'validates bulk emails successfully' do
      result = client.validate_bulk(['valid@example.com', 'invalid@'])
      
      expect(result).to be_a(Mailchk::BulkValidationResult)
      expect(result.total).to eq(2)
      expect(result.valid).to eq(1)
      expect(result.invalid).to eq(1)
      expect(result.results).to have(2).items
    end

    it 'raises error for nil emails' do
      expect {
        client.validate_bulk(nil)
      }.to raise_error(ArgumentError, /Emails cannot be nil/)
    end

    it 'raises error for empty emails array' do
      expect {
        client.validate_bulk([])
      }.to raise_error(ArgumentError, /Emails array cannot be empty/)
    end

    it 'raises error for too many emails' do
      emails = (1..101).map { |i| "test#{i}@example.com" }
      expect {
        client.validate_bulk(emails)
      }.to raise_error(ArgumentError, /Too many emails/)
    end

    it 'raises error for invalid email in array' do
      expect {
        client.validate_bulk(['valid@example.com', 'invalid-email'])
      }.to raise_error(ArgumentError, /Invalid email at index 1/)
    end
  end

  describe '#usage' do
    let(:usage_response) do
      {
        'plan' => 'pro',
        'used' => 150,
        'limit' => 1000,
        'remaining' => 850,
        'reset_date' => '2024-12-01T00:00:00'
      }
    end

    before do
      stub_request(:get, "#{client.http_client.base_url}/usage")
        .to_return(
          status: 200,
          body: usage_response.to_json
        )
    end

    it 'gets usage information successfully' do
      result = client.usage
      
      expect(result).to be_a(Mailchk::UsageInfo)
      expect(result.plan).to eq('pro')
      expect(result.used).to eq(150)
      expect(result.limit).to eq(1000)
      expect(result.remaining).to eq(850)
    end
  end

  describe 'convenience methods' do
    let(:validation_response) do
      {
        'email' => 'test@example.com',
        'valid' => true,
        'disposable' => false,
        'risk_score' => 'low',
        'deliverability_score' => 85
      }
    end

    before do
      stub_request(:post, "#{client.http_client.base_url}/check")
        .to_return(status: 200, body: validation_response.to_json)
    end

    describe '#valid?' do
      it 'returns true for valid email' do
        expect(client.valid?('test@example.com')).to be true
      end
    end

    describe '#disposable?' do
      it 'returns false for non-disposable email' do
        expect(client.disposable?('test@example.com')).to be false
      end
    end

    describe '#safe?' do
      it 'returns true for safe email' do
        expect(client.safe?('test@example.com')).to be true
      end
    end

    describe '#high_risk?' do
      it 'returns false for low risk email' do
        expect(client.high_risk?('test@example.com')).to be false
      end
    end

    describe '#risk_score' do
      it 'returns risk score' do
        expect(client.risk_score('test@example.com')).to eq('low')
      end
    end

    describe '#deliverability_score' do
      it 'returns deliverability score' do
        expect(client.deliverability_score('test@example.com')).to eq(85)
      end
    end

    describe '#deliverable?' do
      it 'returns true for deliverable email with default threshold' do
        expect(client.deliverable?('test@example.com')).to be true
      end

      it 'returns true for deliverable email with custom threshold' do
        expect(client.deliverable?('test@example.com', 80)).to be true
      end
    end
  end
end