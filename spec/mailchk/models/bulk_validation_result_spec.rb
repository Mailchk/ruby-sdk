require 'spec_helper'

RSpec.describe Mailchk::BulkValidationResult do
  # API returns {"results": [...]} only — no top-level count keys
  let(:results_only_data) do
    {
      'results' => [
        {
          'email'      => 'valid@example.com',
          'valid'      => true,
          'disposable' => false,
          'risk_score' => 'low'
        },
        {
          'email'      => 'disposable@tempmail.com',
          'valid'      => true,
          'disposable' => true,
          'risk_score' => 'medium'
        },
        {
          'email'      => 'invalid@nowhere.invalid',
          'valid'      => false,
          'disposable' => false,
          'risk_score' => 'high'
        }
      ]
    }
  end

  describe '#initialize' do
    it 'derives total from results list' do
      result = described_class.new(results_only_data)
      expect(result.total).to eq(3)
    end

    it 'derives valid count from results list' do
      result = described_class.new(results_only_data)
      expect(result.valid).to eq(2)
    end

    it 'derives invalid count from results list' do
      result = described_class.new(results_only_data)
      expect(result.invalid).to eq(1)
    end

    it 'derives disposable count from results list' do
      result = described_class.new(results_only_data)
      expect(result.disposable).to eq(1)
    end

    it 'parses each result as a ValidationResult' do
      result = described_class.new(results_only_data)
      expect(result.results).to all(be_a(Mailchk::ValidationResult))
      expect(result.results.first.email).to eq('valid@example.com')
    end

    it 'initializes cleanly from empty data' do
      result = described_class.new

      expect(result.total).to eq(0)
      expect(result.valid).to eq(0)
      expect(result.invalid).to eq(0)
      expect(result.disposable).to eq(0)
      expect(result.results).to be_empty
    end

    it 'handles symbol keys' do
      symbol_data = {
        results: results_only_data['results'].map { |r| r.transform_keys(&:to_sym) }
      }
      result = described_class.new(symbol_data)
      expect(result.total).to eq(3)
    end

    it 'ignores any top-level count keys that may appear in the response' do
      data_with_counts = results_only_data.merge(
        'total' => 99, 'valid' => 99, 'invalid' => 99, 'disposable' => 99
      )
      result = described_class.new(data_with_counts)
      # counts must still be derived from results, ignoring the top-level keys
      expect(result.total).to eq(3)
      expect(result.valid).to eq(2)
      expect(result.invalid).to eq(1)
      expect(result.disposable).to eq(1)
    end
  end

  # -----------------------------------------------------------------------
  # Spec-required percentage helpers
  # -----------------------------------------------------------------------
  describe '#get_valid_percentage' do
    it 'calculates the valid percentage' do
      result = described_class.new(results_only_data)
      expect(result.get_valid_percentage).to eq(66.67)
    end

    it 'returns 0.0 when there are no results' do
      expect(described_class.new.get_valid_percentage).to eq(0.0)
    end
  end

  describe '#get_disposable_percentage' do
    it 'calculates the disposable percentage' do
      result = described_class.new(results_only_data)
      expect(result.get_disposable_percentage).to eq(33.33)
    end

    it 'returns 0.0 when there are no results' do
      expect(described_class.new.get_disposable_percentage).to eq(0.0)
    end
  end

  # -----------------------------------------------------------------------
  # Ruby-idiomatic aliases
  # -----------------------------------------------------------------------
  describe 'Ruby-idiomatic percentage aliases' do
    let(:result) { described_class.new(results_only_data) }

    it '#valid_percentage delegates to #get_valid_percentage' do
      expect(result.valid_percentage).to eq(result.get_valid_percentage)
    end

    it '#disposable_percentage delegates to #get_disposable_percentage' do
      expect(result.disposable_percentage).to eq(result.get_disposable_percentage)
    end

    it '#invalid_percentage calculates correctly' do
      expect(result.invalid_percentage).to eq(33.33)
    end
  end

  # -----------------------------------------------------------------------
  # Filtering helpers
  # -----------------------------------------------------------------------
  describe 'filtering helpers' do
    let(:result) { described_class.new(results_only_data) }

    describe '#valid_emails' do
      it 'returns only valid emails' do
        valid_emails = result.valid_emails
        expect(valid_emails).to have(2).items
        expect(valid_emails.map(&:email)).to contain_exactly('valid@example.com', 'disposable@tempmail.com')
      end
    end

    describe '#invalid_emails' do
      it 'returns only invalid emails' do
        invalid_emails = result.invalid_emails
        expect(invalid_emails).to have(1).item
        expect(invalid_emails.first.email).to eq('invalid@nowhere.invalid')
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
      it 'returns only safe emails (valid AND low/medium risk)' do
        safe_emails = result.safe_emails
        # valid@example.com (valid, low) → safe
        # disposable@tempmail.com (valid, medium) → safe
        # invalid@nowhere.invalid (invalid, high) → not safe
        expect(safe_emails).to have(2).items
      end
    end

    describe '#high_risk_emails' do
      it 'returns only high/critical risk emails' do
        high_risk = result.high_risk_emails
        expect(high_risk).to have(1).item
        expect(high_risk.first.email).to eq('invalid@nowhere.invalid')
      end
    end
  end

  describe '#to_h' do
    it 'includes all computed count fields' do
      result = described_class.new(results_only_data)
      hash = result.to_h

      expect(hash['total']).to eq(3)
      expect(hash['valid']).to eq(2)
      expect(hash['invalid']).to eq(1)
      expect(hash['disposable']).to eq(1)
      expect(hash['results']).to be_an(Array)
      expect(hash['results'].first).to be_a(Hash)
    end
  end

  describe '.from_hash' do
    it 'creates instance from hash' do
      result = described_class.from_hash(results_only_data)

      expect(result).to be_a(described_class)
      expect(result.total).to eq(3)
    end

    it 'returns a new empty instance for nil' do
      result = described_class.from_hash(nil)
      expect(result).to be_a(described_class)
      expect(result.total).to eq(0)
    end
  end
end
