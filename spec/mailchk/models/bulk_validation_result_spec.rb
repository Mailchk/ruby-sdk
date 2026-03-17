require 'spec_helper'

RSpec.describe Mailchk::BulkValidationResult do
  let(:bulk_data) do
    {
      'total' => 3,
      'valid' => 2,
      'invalid' => 1,
      'disposable' => 1,
      'results' => [
        {
          'email' => 'valid@example.com',
          'valid' => true,
          'disposable' => false,
          'risk_score' => 'low'
        },
        {
          'email' => 'disposable@tempmail.com',
          'valid' => true,
          'disposable' => true,
          'risk_score' => 'medium'
        },
        {
          'email' => 'invalid-email',
          'valid' => false,
          'disposable' => false,
          'risk_score' => 'high'
        }
      ]
    }
  end

  describe '#initialize' do
    it 'initializes with valid data' do
      result = described_class.new(bulk_data)
      
      expect(result.total).to eq(3)
      expect(result.valid).to eq(2)
      expect(result.invalid).to eq(1)
      expect(result.disposable).to eq(1)
      expect(result.results).to have(3).items
    end

    it 'initializes with empty data' do
      result = described_class.new
      
      expect(result.total).to eq(0)
      expect(result.valid).to eq(0)
      expect(result.invalid).to eq(0)
      expect(result.disposable).to eq(0)
      expect(result.results).to be_empty
    end

    it 'handles symbol keys' do
      symbol_data = bulk_data.transform_keys(&:to_sym)
      symbol_data[:results] = symbol_data[:results].map { |r| r.transform_keys(&:to_sym) }
      
      result = described_class.new(symbol_data)
      expect(result.total).to eq(3)
    end

    it 'parses validation results correctly' do
      result = described_class.new(bulk_data)
      
      expect(result.results).to all(be_a(Mailchk::ValidationResult))
      expect(result.results.first.email).to eq('valid@example.com')
      expect(result.results.first.valid).to be true
    end
  end

  describe 'percentage methods' do
    let(:result) { described_class.new(bulk_data) }

    describe '#valid_percentage' do
      it 'calculates valid percentage correctly' do
        expect(result.valid_percentage).to eq(66.67)
      end

      it 'returns 0 for empty results' do
        empty_result = described_class.new
        expect(empty_result.valid_percentage).to eq(0.0)
      end
    end

    describe '#invalid_percentage' do
      it 'calculates invalid percentage correctly' do
        expect(result.invalid_percentage).to eq(33.33)
      end
    end

    describe '#disposable_percentage' do
      it 'calculates disposable percentage correctly' do
        expect(result.disposable_percentage).to eq(33.33)
      end
    end
  end

  describe 'Rails-friendly filtering methods' do
    let(:result) { described_class.new(bulk_data) }

    describe '#valid_emails' do
      it 'returns only valid emails' do
        valid_emails = result.valid_emails
        expect(valid_emails).to have(2).items
        expect(valid_emails.map(&:email)).to include('valid@example.com', 'disposable@tempmail.com')
      end
    end

    describe '#invalid_emails' do
      it 'returns only invalid emails' do
        invalid_emails = result.invalid_emails
        expect(invalid_emails).to have(1).item
        expect(invalid_emails.first.email).to eq('invalid-email')
      end
    end

    describe '#disposable_emails' do
      it 'returns only disposable emails' do
        disposable_emails = result.disposable_emails
        expect(disposable_emails).to have(1).item
        expect(disposable_emails.first.email).to eq('disposable@tempmail.com')
      end
    end

    describe '#safe_emails' do
      it 'returns only safe emails' do
        safe_emails = result.safe_emails
        expect(safe_emails).to have(1).item
        expect(safe_emails.first.email).to eq('valid@example.com')
      end
    end

    describe '#high_risk_emails' do
      it 'returns only high risk emails' do
        high_risk_emails = result.high_risk_emails
        expect(high_risk_emails).to have(1).item
        expect(high_risk_emails.first.email).to eq('invalid-email')
      end
    end
  end

  describe '#to_h' do
    it 'converts to hash correctly' do
      result = described_class.new(bulk_data)
      hash = result.to_h
      
      expect(hash['total']).to eq(3)
      expect(hash['valid']).to eq(2)
      expect(hash['results']).to be_an(Array)
      expect(hash['results'].first).to be_a(Hash)
    end
  end

  describe '.from_hash' do
    it 'creates instance from hash' do
      result = described_class.from_hash(bulk_data)
      
      expect(result).to be_a(described_class)
      expect(result.total).to eq(3)
    end

    it 'returns new instance for nil' do
      result = described_class.from_hash(nil)
      expect(result).to be_a(described_class)
    end
  end
end