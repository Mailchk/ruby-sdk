require 'spec_helper'

RSpec.describe Mailchk::ValidationResult do
  let(:valid_data) do
    {
      'email' => 'test@example.com',
      'domain' => 'example.com',
      'valid' => true,
      'disposable' => false,
      'scam_domain' => false,
      'mx_exists' => true,
      'mx_records' => [
        { 'exchange' => 'mail.example.com', 'priority' => 10 }
      ],
      'blacklisted_mx' => false,
      'free_email' => false,
      'did_you_mean' => nil,
      'risk_score' => 'low',
      'risk_factors' => [],
      'reason' => nil,
      'email_provider' => 'Example Corp',
      'deliverability_score' => 85,
      'spf' => 'pass',
      'dmarc' => 'pass',
      'normalized_email' => 'test@example.com',
      'is_aliased' => false,
      'alias_type' => nil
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
  end

  describe 'helper methods' do
    let(:low_risk_result) { described_class.new(valid_data) }
    let(:high_risk_result) do
      described_class.new(valid_data.merge('risk_score' => 'high'))
    end
    let(:critical_risk_result) do
      described_class.new(valid_data.merge('risk_score' => 'critical'))
    end
    let(:low_deliverability_result) do
      described_class.new(valid_data.merge('deliverability_score' => 30))
    end

    describe '#safe?' do
      it 'returns true for valid, low risk email' do
        expect(low_risk_result.safe?).to be true
      end

      it 'returns false for high risk email' do
        expect(high_risk_result.safe?).to be false
      end

      it 'returns false for invalid email' do
        invalid_result = described_class.new(valid_data.merge('valid' => false))
        expect(invalid_result.safe?).to be false
      end
    end

    describe '#high_risk?' do
      it 'returns false for low risk' do
        expect(low_risk_result.high_risk?).to be false
      end

      it 'returns true for high risk' do
        expect(high_risk_result.high_risk?).to be true
      end

      it 'returns true for critical risk' do
        expect(critical_risk_result.high_risk?).to be true
      end
    end

    describe '#deliverable?' do
      it 'returns true with default threshold' do
        expect(low_risk_result.deliverable?).to be true
      end

      it 'returns false with high threshold' do
        expect(low_deliverability_result.deliverable?).to be false
      end

      it 'returns true with custom low threshold' do
        expect(low_deliverability_result.deliverable?(25)).to be true
      end
    end

    describe '#valid_auth?' do
      it 'returns true when SPF and DMARC pass' do
        expect(low_risk_result.valid_auth?).to be true
      end

      it 'returns false when SPF fails' do
        spf_fail_result = described_class.new(valid_data.merge('spf' => 'fail'))
        expect(spf_fail_result.valid_auth?).to be false
      end

      it 'returns false when DMARC fails' do
        dmarc_fail_result = described_class.new(valid_data.merge('dmarc' => 'fail'))
        expect(dmarc_fail_result.valid_auth?).to be false
      end
    end

    describe 'Rails-friendly methods' do
      it '#disposable? returns disposable status' do
        expect(low_risk_result.disposable?).to be false
      end

      it '#scam_domain? returns scam domain status' do
        expect(low_risk_result.scam_domain?).to be false
      end

      it '#free_email? returns free email status' do
        expect(low_risk_result.free_email?).to be false
      end

      it '#aliased? returns alias status' do
        expect(low_risk_result.aliased?).to be false
      end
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