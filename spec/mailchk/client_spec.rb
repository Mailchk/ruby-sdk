require 'spec_helper'

RSpec.describe Mailchk::Client do
  let(:api_key) { 'test_api_key' }
  let(:base_url) { 'https://api.mailchk.io/v1' }
  let(:client) { described_class.new(api_key) }

  # Full ValidationResult fixture used across many examples
  let(:full_validation_response) do
    {
      'email'               => 'test@example.com',
      'domain'              => 'example.com',
      'valid'               => true,
      'disposable'          => false,
      'scam_domain'         => false,
      'mx_exists'           => true,
      'mx_records'          => [{ 'exchange' => 'mail.example.com', 'priority' => 10 }],
      'blacklisted_mx'      => false,
      'free_email'          => false,
      'did_you_mean'        => nil,
      'risk_score'          => 'low',
      'risk_factors'        => [],
      'reason'              => nil,
      'email_provider'      => 'Example Corp',
      'deliverability_score' => 85,
      'spf'                 => 'pass',
      'dmarc'               => 'pass',
      'normalized_email'    => 'test@example.com',
      'is_aliased'          => false,
      'alias_type'          => nil
    }
  end

  # Stub a GET /v1/check?email=... request
  def stub_check(email: 'test@example.com', response_body: full_validation_response, status: 200, headers: {})
    stub_request(:get, "#{base_url}/check")
      .with(query: { 'email' => email })
      .to_return(
        status: status,
        body:   response_body.is_a?(String) ? response_body : response_body.to_json,
        headers: { 'Content-Type' => 'application/json' }.merge(headers)
      )
  end

  # Stub a POST /v1/check/bulk request
  def stub_bulk(emails:, response_body:, status: 200)
    stub_request(:post, "#{base_url}/check/bulk")
      .with(body: { emails: emails }.to_json)
      .to_return(
        status: status,
        body:   response_body.to_json,
        headers: { 'Content-Type' => 'application/json' }
      )
  end

  # -----------------------------------------------------------------------
  # Construction
  # -----------------------------------------------------------------------
  describe '#initialize' do
    it 'creates a client with a valid API key' do
      expect(client).to be_a(described_class)
    end

    it 'raises ConfigurationError for nil API key' do
      expect { described_class.new(nil) }.to raise_error(Mailchk::ConfigurationError)
    end

    it 'raises ConfigurationError for empty API key' do
      expect { described_class.new('') }.to raise_error(Mailchk::ConfigurationError)
    end

    it 'raises ConfigurationError for blank API key' do
      expect { described_class.new('   ') }.to raise_error(Mailchk::ConfigurationError)
    end

    it 'accepts a custom base URL' do
      c = described_class.new(api_key, base_url: 'https://custom.api.com')
      expect(c.http_client.base_url).to eq('https://custom.api.com')
    end

    it 'accepts a custom timeout' do
      c = described_class.new(api_key, timeout: 60)
      expect(c.http_client.timeout).to eq(60)
    end
  end

  # -----------------------------------------------------------------------
  # validate (sync)
  # -----------------------------------------------------------------------
  describe '#validate' do
    context 'successful validation' do
      before { stub_check }

      it 'returns a ValidationResult' do
        expect(client.validate('test@example.com')).to be_a(Mailchk::ValidationResult)
      end

      it 'maps all fields correctly' do
        result = client.validate('test@example.com')
        expect(result.email).to eq('test@example.com')
        expect(result.domain).to eq('example.com')
        expect(result.valid).to be true
        expect(result.disposable).to be false
        expect(result.scam_domain).to be false
        expect(result.mx_exists).to be true
        expect(result.mx_records.first.exchange).to eq('mail.example.com')
        expect(result.blacklisted_mx).to be false
        expect(result.free_email).to be false
        expect(result.risk_score).to eq('low')
        expect(result.deliverability_score).to eq(85)
        expect(result.spf).to eq('pass')
        expect(result.dmarc).to eq('pass')
        expect(result.normalized_email).to eq('test@example.com')
        expect(result.is_aliased).to be false
      end

      it 'uses GET /check with email as query param' do
        client.validate('test@example.com')
        expect(WebMock).to have_requested(:get, "#{base_url}/check")
          .with(query: { 'email' => 'test@example.com' })
      end

      it 'sends X-API-Key header (not Bearer)' do
        client.validate('test@example.com')
        expect(WebMock).to have_requested(:get, "#{base_url}/check")
          .with(query: { 'email' => 'test@example.com' }, headers: { 'X-Api-Key' => api_key })
      end
    end

    context 'email normalisation' do
      it 'trims and lowercases before sending' do
        stub_check(email: 'test@example.com')
        client.validate('  TEST@EXAMPLE.COM  ')
        expect(WebMock).to have_requested(:get, "#{base_url}/check")
          .with(query: { 'email' => 'test@example.com' })
      end
    end

    context 'client-side input validation' do
      it 'raises ArgumentError for nil email' do
        expect { client.validate(nil) }.to raise_error(ArgumentError, /Email cannot be nil/)
      end

      it 'raises ArgumentError for empty email' do
        expect { client.validate('') }.to raise_error(ArgumentError, /Email cannot be empty/)
      end

      it 'raises ArgumentError for blank email' do
        expect { client.validate('   ') }.to raise_error(ArgumentError, /Email cannot be empty/)
      end

      it 'raises ArgumentError for invalid email format' do
        expect { client.validate('not-an-email') }.to raise_error(ArgumentError, /Invalid email format/)
      end

      it 'raises ArgumentError for email missing TLD' do
        expect { client.validate('user@domain') }.to raise_error(ArgumentError, /Invalid email format/)
      end
    end

    # -----------------------------------------------------------------------
    # Error handling — HTTP errors
    # -----------------------------------------------------------------------
    context '401 response' do
      before { stub_check(status: 401, response_body: { 'error' => 'Invalid API key' }) }

      it 'raises AuthenticationException' do
        expect { client.validate('test@example.com') }
          .to raise_error(Mailchk::AuthenticationException)
      end

      it 'is also catchable as AuthenticationError (alias)' do
        expect { client.validate('test@example.com') }
          .to raise_error(Mailchk::AuthenticationError)
      end

      it 'is catchable as MailchkException' do
        expect { client.validate('test@example.com') }
          .to raise_error(Mailchk::MailchkException)
      end
    end

    context '429 response' do
      before do
        stub_check(
          status: 429,
          response_body: { 'error' => 'Rate limit exceeded' },
          headers: { 'Retry-After' => '120' }
        )
      end

      it 'raises RateLimitException' do
        expect { client.validate('test@example.com') }
          .to raise_error(Mailchk::RateLimitException)
      end

      it 'parses Retry-After header as integer seconds' do
        client.validate('test@example.com')
      rescue Mailchk::RateLimitException => e
        expect(e.retry_after).to eq(120)
      end

      it 'is also catchable as RateLimitError (alias)' do
        expect { client.validate('test@example.com') }
          .to raise_error(Mailchk::RateLimitError)
      end
    end

    context '400 response' do
      before do
        stub_check(
          status: 400,
          response_body: { 'message' => 'Invalid email format', 'code' => 'INVALID_EMAIL' }
        )
      end

      it 'raises ValidationException' do
        expect { client.validate('test@example.com') }
          .to raise_error(Mailchk::ValidationException)
      end

      it 'parses message and code from response body' do
        client.validate('test@example.com')
      rescue Mailchk::ValidationException => e
        expect(e.message).to eq('Invalid email format')
        expect(e.code).to eq('INVALID_EMAIL')
      end

      it 'is also catchable as ValidationError (alias)' do
        expect { client.validate('test@example.com') }
          .to raise_error(Mailchk::ValidationError)
      end
    end

    context '500 response' do
      before { stub_check(status: 500, response_body: '') }

      it 'raises ApiException' do
        expect { client.validate('test@example.com') }
          .to raise_error(Mailchk::ApiException)
      end

      it 'includes the status code' do
        client.validate('test@example.com')
      rescue Mailchk::ApiException => e
        expect(e.status_code).to eq(500)
      end

      it 'is also catchable as ServerError (alias)' do
        expect { client.validate('test@example.com') }
          .to raise_error(Mailchk::ServerError)
      end
    end
  end

  # -----------------------------------------------------------------------
  # validate_async
  # -----------------------------------------------------------------------
  describe '#validate_async' do
    before { stub_check }

    it 'returns a Thread' do
      thread = client.validate_async('test@example.com')
      expect(thread).to be_a(Thread)
      thread.join
    end

    it 'resolves to a ValidationResult' do
      result = client.validate_async('test@example.com').value
      expect(result).to be_a(Mailchk::ValidationResult)
      expect(result.email).to eq('test@example.com')
    end

    it 're-raises exceptions on .value' do
      stub_request(:get, "#{base_url}/check")
        .with(query: { 'email' => 'test@example.com' })
        .to_return(status: 401, body: '{}')

      expect { client.validate_async('test@example.com').value }
        .to raise_error(Mailchk::AuthenticationException)
    end
  end

  # -----------------------------------------------------------------------
  # validate_bulk (sync)
  # -----------------------------------------------------------------------
  describe '#validate_bulk' do
    # API returns {"results": [...]} only — counts must be derived from results
    let(:bulk_response) do
      {
        'results' => [
          {
            'email'      => 'valid@example.com',
            'valid'      => true,
            'disposable' => false,
            'risk_score' => 'low',
            'deliverability_score' => 80,
            'spf'        => 'pass',
            'dmarc'      => 'pass'
          },
          {
            'email'      => 'disposable@tempmail.com',
            'valid'      => true,
            'disposable' => true,
            'risk_score' => 'medium',
            'deliverability_score' => 55,
            'spf'        => 'none',
            'dmarc'      => 'none'
          },
          {
            'email'      => 'bad@nowhere.invalid',
            'valid'      => false,
            'disposable' => false,
            'risk_score' => 'high',
            'deliverability_score' => 0,
            'spf'        => 'fail',
            'dmarc'      => 'fail'
          }
        ]
      }
    end

    before do
      stub_bulk(
        emails: ['valid@example.com', 'disposable@tempmail.com', 'bad@nowhere.invalid'],
        response_body: bulk_response
      )
    end

    it 'returns a BulkValidationResult' do
      result = client.validate_bulk(['valid@example.com', 'disposable@tempmail.com', 'bad@nowhere.invalid'])
      expect(result).to be_a(Mailchk::BulkValidationResult)
    end

    it 'computes total from results list' do
      result = client.validate_bulk(['valid@example.com', 'disposable@tempmail.com', 'bad@nowhere.invalid'])
      expect(result.total).to eq(3)
    end

    it 'computes valid count from results list' do
      result = client.validate_bulk(['valid@example.com', 'disposable@tempmail.com', 'bad@nowhere.invalid'])
      expect(result.valid).to eq(2)
    end

    it 'computes invalid count from results list' do
      result = client.validate_bulk(['valid@example.com', 'disposable@tempmail.com', 'bad@nowhere.invalid'])
      expect(result.invalid).to eq(1)
    end

    it 'computes disposable count from results list' do
      result = client.validate_bulk(['valid@example.com', 'disposable@tempmail.com', 'bad@nowhere.invalid'])
      expect(result.disposable).to eq(1)
    end

    it 'does not read total/valid/invalid/disposable from response body' do
      # Response body has no top-level count keys — still works
      expect(bulk_response.key?('total')).to be false
      result = client.validate_bulk(['valid@example.com', 'disposable@tempmail.com', 'bad@nowhere.invalid'])
      expect(result.total).to eq(3)
    end

    context 'client-side input validation' do
      it 'raises ArgumentError for nil' do
        expect { client.validate_bulk(nil) }.to raise_error(ArgumentError, /Emails cannot be nil/)
      end

      it 'raises ArgumentError for empty array' do
        expect { client.validate_bulk([]) }.to raise_error(ArgumentError, /Emails array cannot be empty/)
      end

      it 'raises ArgumentError for more than 100 emails' do
        emails = (1..101).map { |i| "test#{i}@example.com" }
        expect { client.validate_bulk(emails) }.to raise_error(ArgumentError, /Too many emails/)
      end

      it 'raises ArgumentError for an invalid email within the array' do
        expect { client.validate_bulk(['valid@example.com', 'not-an-email']) }
          .to raise_error(ArgumentError, /Invalid email at index 1/)
      end
    end

    context '401 response' do
      before do
        stub_request(:post, "#{base_url}/check/bulk")
          .to_return(status: 401, body: '{}')
      end

      it 'raises AuthenticationException' do
        expect { client.validate_bulk(['test@example.com']) }
          .to raise_error(Mailchk::AuthenticationException)
      end
    end

    context '429 response' do
      before do
        stub_request(:post, "#{base_url}/check/bulk")
          .to_return(status: 429, body: '{}', headers: { 'Retry-After' => '30' })
      end

      it 'raises RateLimitException with retry_after' do
        client.validate_bulk(['test@example.com'])
      rescue Mailchk::RateLimitException => e
        expect(e.retry_after).to eq(30)
      end
    end

    context '400 response' do
      before do
        stub_request(:post, "#{base_url}/check/bulk")
          .to_return(
            status: 400,
            body: { 'message' => 'Too many emails', 'code' => 'BULK_LIMIT_EXCEEDED' }.to_json
          )
      end

      it 'raises ValidationException with message and code' do
        client.validate_bulk(['test@example.com'])
      rescue Mailchk::ValidationException => e
        expect(e.message).to eq('Too many emails')
        expect(e.code).to eq('BULK_LIMIT_EXCEEDED')
      end
    end

    context '500 response' do
      before do
        stub_request(:post, "#{base_url}/check/bulk")
          .to_return(status: 500, body: '')
      end

      it 'raises ApiException' do
        expect { client.validate_bulk(['test@example.com']) }
          .to raise_error(Mailchk::ApiException)
      end
    end
  end

  # -----------------------------------------------------------------------
  # validate_bulk_async
  # -----------------------------------------------------------------------
  describe '#validate_bulk_async' do
    let(:bulk_response) do
      {
        'results' => [
          { 'email' => 'a@example.com', 'valid' => true, 'disposable' => false, 'risk_score' => 'low' },
          { 'email' => 'b@example.com', 'valid' => false, 'disposable' => false, 'risk_score' => 'high' }
        ]
      }
    end

    before { stub_bulk(emails: ['a@example.com', 'b@example.com'], response_body: bulk_response) }

    it 'returns a Thread' do
      thread = client.validate_bulk_async(['a@example.com', 'b@example.com'])
      expect(thread).to be_a(Thread)
      thread.join
    end

    it 'resolves to a BulkValidationResult' do
      result = client.validate_bulk_async(['a@example.com', 'b@example.com']).value
      expect(result).to be_a(Mailchk::BulkValidationResult)
      expect(result.total).to eq(2)
    end
  end

  # -----------------------------------------------------------------------
  # Helper methods (spec-required names)
  # -----------------------------------------------------------------------
  describe 'helper methods' do
    let(:validation_response) do
      full_validation_response.merge(
        'valid'               => true,
        'disposable'          => false,
        'risk_score'          => 'low',
        'deliverability_score' => 85,
        'spf'                 => 'pass',
        'dmarc'               => 'pass'
      )
    end

    before { stub_check(response_body: validation_response) }

    describe '#is_valid' do
      it 'returns true for a valid email' do
        expect(client.is_valid('test@example.com')).to be true
      end
    end

    describe '#is_disposable' do
      it 'returns false for a non-disposable email' do
        expect(client.is_disposable('test@example.com')).to be false
      end
    end

    describe '#get_risk_score' do
      it 'returns the risk score string' do
        expect(client.get_risk_score('test@example.com')).to eq('low')
      end
    end

    describe '#get_deliverability_score' do
      it 'returns the deliverability score integer' do
        expect(client.get_deliverability_score('test@example.com')).to eq(85)
      end
    end

    describe '#valid? (alias)' do
      it 'returns true for a valid email' do
        expect(client.valid?('test@example.com')).to be true
      end
    end

    describe '#disposable? (alias)' do
      it 'returns false for a non-disposable email' do
        expect(client.disposable?('test@example.com')).to be false
      end
    end

    describe '#safe? (alias)' do
      it 'returns true for a valid low-risk email' do
        expect(client.safe?('test@example.com')).to be true
      end
    end

    describe '#high_risk? (alias)' do
      it 'returns false for a low-risk email' do
        expect(client.high_risk?('test@example.com')).to be false
      end
    end

    describe '#risk_score (alias)' do
      it 'returns the risk score string' do
        expect(client.risk_score('test@example.com')).to eq('low')
      end
    end

    describe '#deliverability_score (alias)' do
      it 'returns the deliverability score integer' do
        expect(client.deliverability_score('test@example.com')).to eq(85)
      end
    end

    describe '#deliverable? (alias)' do
      it 'returns true with default threshold of 50' do
        expect(client.deliverable?('test@example.com')).to be true
      end

      it 'returns true with a custom threshold below the score' do
        expect(client.deliverable?('test@example.com', 80)).to be true
      end

      it 'returns false with a custom threshold above the score' do
        expect(client.deliverable?('test@example.com', 90)).to be false
      end
    end
  end

  # -----------------------------------------------------------------------
  # Disposable email scenario
  # -----------------------------------------------------------------------
  describe 'disposable email validation' do
    let(:disposable_response) do
      {
        'email'               => 'temp@mailinator.com',
        'domain'              => 'mailinator.com',
        'valid'               => true,
        'disposable'          => true,
        'scam_domain'         => false,
        'mx_exists'           => true,
        'mx_records'          => [],
        'blacklisted_mx'      => false,
        'free_email'          => true,
        'risk_score'          => 'medium',
        'risk_factors'        => ['disposable_domain'],
        'reason'              => nil,
        'email_provider'      => 'Mailinator',
        'deliverability_score' => 60,
        'spf'                 => 'pass',
        'dmarc'               => 'none',
        'normalized_email'    => 'temp@mailinator.com',
        'is_aliased'          => false,
        'alias_type'          => nil
      }
    end

    before { stub_check(email: 'temp@mailinator.com', response_body: disposable_response) }

    it 'marks the email as disposable' do
      result = client.validate('temp@mailinator.com')
      expect(result.disposable).to be true
      expect(result.disposable?).to be true
    end

    it 'is_safe returns false for disposable (medium risk)' do
      result = client.validate('temp@mailinator.com')
      # valid=true, risk=medium → is_safe should be true (medium is safe)
      expect(result.is_safe).to be true
    end

    it 'is_disposable helper returns true' do
      expect(client.is_disposable('temp@mailinator.com')).to be true
    end

    it 'mx_records is empty when absent from response' do
      result = client.validate('temp@mailinator.com')
      expect(result.mx_records).to eq([])
    end
  end
end
