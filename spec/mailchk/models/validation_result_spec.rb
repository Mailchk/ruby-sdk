require 'spec_helper'

RSpec.describe Mailchk::ValidationResult do
  let(:valid_data) do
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

  describe '#initialize' do
    it 'initializes with valid data' do
      result = described_class.new(valid_data)

      expect(result.email).to eq('test@example.com')
      expect(result.domain).to eq('example.com')
      expect(result.valid).to be true
      expect(result.disposable).to be false
      expect(result.risk_score).to eq('low')
      expect(result.deliverability_score).to eq(85)
    end

    it 'initializes with empty data' do
      result = described_class.new

      expect(result.email).to eq('')
      expect(result.domain).to eq('')
      expect(result.valid).to be false
      expect(result.deliverability_score).to eq(0)
    end

    it 'handles symbol keys' do
      symbol_data = valid_data.transform_keys(&:to_sym)
      result = described_class.new(symbol_data)

      expect(result.email).to eq('test@example.com')
      expect(result.valid).to be true
    end

    it 'parses MX records correctly' do
      result = described_class.new(valid_data)

      expect(result.mx_records).to have(1).item
      expect(result.mx_records.first).to be_a(Mailchk::MxRecord)
      expect(result.mx_records.first.exchange).to eq('mail.example.com')
      expect(result.mx_records.first.priority).to eq(10)
    end

    it 'treats absent mx_records key as empty array' do
      data = valid_data.reject { |k, _| k == 'mx_records' }
      result = described_class.new(data)
      expect(result.mx_records).to eq([])
    end

    it 'treats null mx_records as empty array' do
      result = described_class.new(valid_data.merge('mx_records' => nil))
      expect(result.mx_records).to eq([])
    end
  end

  # -----------------------------------------------------------------------
  # Spec-required helper methods
  # -----------------------------------------------------------------------
  describe '#is_safe' do
    it 'returns true when valid and risk_score is low' do
      result = described_class.new(valid_data)
      expect(result.is_safe).to be true
    end

    it 'returns true when valid and risk_score is medium' do
      result = described_class.new(valid_data.merge('risk_score' => 'medium'))
      expect(result.is_safe).to be true
    end

    it 'returns false when valid but risk_score is high' do
      result = described_class.new(valid_data.merge('risk_score' => 'high'))
      expect(result.is_safe).to be false
    end

    it 'returns false when valid but risk_score is critical' do
      result = described_class.new(valid_data.merge('risk_score' => 'critical'))
      expect(result.is_safe).to be false
    end

    it 'returns false when invalid regardless of risk_score' do
      result = described_class.new(valid_data.merge('valid' => false, 'risk_score' => 'low'))
      expect(result.is_safe).to be false
    end
  end

  describe '#is_high_risk' do
    it 'returns false for low risk' do
      result = described_class.new(valid_data)
      expect(result.is_high_risk).to be false
    end

    it 'returns false for medium risk' do
      result = described_class.new(valid_data.merge('risk_score' => 'medium'))
      expect(result.is_high_risk).to be false
    end

    it 'returns true for high risk' do
      result = described_class.new(valid_data.merge('risk_score' => 'high'))
      expect(result.is_high_risk).to be true
    end

    it 'returns true for critical risk' do
      result = described_class.new(valid_data.merge('risk_score' => 'critical'))
      expect(result.is_high_risk).to be true
    end
  end

  describe '#is_deliverable' do
    it 'returns true with default threshold (50) when score is 85' do
      result = described_class.new(valid_data)
      expect(result.is_deliverable).to be true
    end

    it 'returns false with default threshold when score is 30' do
      result = described_class.new(valid_data.merge('deliverability_score' => 30))
      expect(result.is_deliverable).to be false
    end

    it 'returns true with custom threshold below score' do
      result = described_class.new(valid_data.merge('deliverability_score' => 30))
      expect(result.is_deliverable(25)).to be true
    end

    it 'returns true when score equals threshold exactly' do
      result = described_class.new(valid_data.merge('deliverability_score' => 50))
      expect(result.is_deliverable(50)).to be true
    end

    it 'returns false when score is one below threshold' do
      result = described_class.new(valid_data.merge('deliverability_score' => 49))
      expect(result.is_deliverable(50)).to be false
    end
  end

  describe '#has_valid_auth' do
    it 'returns true when both SPF and DMARC are pass' do
      result = described_class.new(valid_data)
      expect(result.has_valid_auth).to be true
    end

    it 'returns false when SPF is fail' do
      result = described_class.new(valid_data.merge('spf' => 'fail'))
      expect(result.has_valid_auth).to be false
    end

    it 'returns false when SPF is none' do
      result = described_class.new(valid_data.merge('spf' => 'none'))
      expect(result.has_valid_auth).to be false
    end

    it 'returns false when DMARC is fail' do
      result = described_class.new(valid_data.merge('dmarc' => 'fail'))
      expect(result.has_valid_auth).to be false
    end

    it 'returns false when DMARC is none' do
      result = described_class.new(valid_data.merge('dmarc' => 'none'))
      expect(result.has_valid_auth).to be false
    end
  end

  # -----------------------------------------------------------------------
  # Ruby-idiomatic aliases
  # -----------------------------------------------------------------------
  describe 'Ruby-idiomatic aliases' do
    let(:result) { described_class.new(valid_data) }

    it '#safe? delegates to #is_safe' do
      expect(result.safe?).to eq(result.is_safe)
    end

    it '#high_risk? delegates to #is_high_risk' do
      expect(result.high_risk?).to eq(result.is_high_risk)
    end

    it '#deliverable? delegates to #is_deliverable' do
      expect(result.deliverable?).to eq(result.is_deliverable)
    end

    it '#valid_auth? delegates to #has_valid_auth' do
      expect(result.valid_auth?).to eq(result.has_valid_auth)
    end

    it '#disposable? returns disposable status' do
      expect(result.disposable?).to be false
    end

    it '#scam_domain? returns scam_domain status' do
      expect(result.scam_domain?).to be false
    end

    it '#free_email? returns free_email status' do
      expect(result.free_email?).to be false
    end

    it '#aliased? returns is_aliased status' do
      expect(result.aliased?).to be false
    end
  end

  describe '#to_h' do
    it 'converts to hash correctly' do
      result = described_class.new(valid_data)
      hash = result.to_h

      expect(hash['email']).to eq('test@example.com')
      expect(hash['valid']).to be true
      expect(hash['mx_records']).to be_an(Array)
      expect(hash['mx_records'].first).to be_a(Hash)
    end
  end

  describe '.from_hash' do
    it 'creates instance from hash' do
      result = described_class.from_hash(valid_data)

      expect(result).to be_a(described_class)
      expect(result.email).to eq('test@example.com')
    end

    it 'returns new instance for nil' do
      result = described_class.from_hash(nil)
      expect(result).to be_a(described_class)
    end
  end
end
