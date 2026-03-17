require 'spec_helper'

RSpec.describe Mailchk::UsageInfo do
  describe '#initialize' do
    it 'initializes with all parameters' do
      usage = described_class.new('pro', 750, 1000, 250, '2024-12-01T10:30:00')
      
      expect(usage.plan).to eq('pro')
      expect(usage.used).to eq(750)
      expect(usage.limit).to eq(1000)
      expect(usage.remaining).to eq(250)
      expect(usage.reset_date).to eq('2024-12-01T10:30:00')
    end

    it 'initializes with defaults' do
      usage = described_class.new
      
      expect(usage.plan).to eq('')
      expect(usage.used).to eq(0)
      expect(usage.limit).to eq(0)
      expect(usage.remaining).to eq(0)
      expect(usage.reset_date).to eq('')
    end

    it 'handles nil values gracefully' do
      usage = described_class.new(nil, nil, nil, nil, nil)
      
      expect(usage.plan).to eq('')
      expect(usage.used).to eq(0)
      expect(usage.limit).to eq(0)
      expect(usage.remaining).to eq(0)
      expect(usage.reset_date).to eq('')
    end
  end

  describe '#percentage_used' do
    it 'calculates percentage correctly' do
      usage = described_class.new('pro', 750, 1000, 250, '')
      expect(usage.percentage_used).to eq(75.0)
    end

    it 'handles exact percentages' do
      usage = described_class.new('pro', 333, 1000, 667, '')
      expect(usage.percentage_used).to eq(33.3)
    end

    it 'returns 0 when limit is zero' do
      usage = described_class.new('free', 100, 0, 0, '')
      expect(usage.percentage_used).to eq(0.0)
    end

    it 'handles over-usage' do
      usage = described_class.new('pro', 1100, 1000, -100, '')
      expect(usage.percentage_used).to eq(110.0)
    end
  end

  describe '#quota_nearly_exhausted?' do
    it 'returns false for usage below threshold' do
      usage = described_class.new('pro', 800, 1000, 200, '')
      expect(usage.quota_nearly_exhausted?).to be false
    end

    it 'returns true for usage above default threshold (90%)' do
      usage = described_class.new('pro', 910, 1000, 90, '')
      expect(usage.quota_nearly_exhausted?).to be true
    end

    it 'returns true for usage above custom threshold' do
      usage = described_class.new('pro', 800, 1000, 200, '')
      expect(usage.quota_nearly_exhausted?(75.0)).to be true
    end

    it 'returns false for usage exactly at threshold' do
      usage = described_class.new('pro', 900, 1000, 100, '')
      expect(usage.quota_nearly_exhausted?(90.0)).to be false
    end
  end

  describe '#quota_exhausted?' do
    it 'returns false when remaining > 0' do
      usage = described_class.new('pro', 750, 1000, 250, '')
      expect(usage.quota_exhausted?).to be false
    end

    it 'returns true when remaining = 0' do
      usage = described_class.new('pro', 1000, 1000, 0, '')
      expect(usage.quota_exhausted?).to be true
    end

    it 'returns true when remaining < 0' do
      usage = described_class.new('pro', 1100, 1000, -100, '')
      expect(usage.quota_exhausted?).to be true
    end
  end

  describe '#reset_date_time' do
    it 'parses valid ISO date' do
      usage = described_class.new('pro', 750, 1000, 250, '2024-12-01T10:30:00')
      date_time = usage.reset_date_time
      
      expect(date_time).to be_a(Time)
      expect(date_time.year).to eq(2024)
      expect(date_time.month).to eq(12)
      expect(date_time.day).to eq(1)
      expect(date_time.hour).to eq(10)
      expect(date_time.min).to eq(30)
    end

    it 'returns nil for empty date' do
      usage = described_class.new('pro', 750, 1000, 250, '')
      expect(usage.reset_date_time).to be_nil
    end

    it 'returns nil for invalid date' do
      usage = described_class.new('pro', 750, 1000, 250, 'invalid-date')
      expect(usage.reset_date_time).to be_nil
    end

    it 'returns nil for malformed date' do
      usage = described_class.new('pro', 750, 1000, 250, '2024-13-45T25:70:80')
      expect(usage.reset_date_time).to be_nil
    end
  end

  describe '#days_until_reset' do
    it 'calculates days until reset' do
      future_date = (Time.now + (5 * 24 * 60 * 60)).strftime('%Y-%m-%dT%H:%M:%S')
      usage = described_class.new('pro', 750, 1000, 250, future_date)
      
      expect(usage.days_until_reset).to eq(5)
    end

    it 'returns nil for invalid date' do
      usage = described_class.new('pro', 750, 1000, 250, 'invalid-date')
      expect(usage.days_until_reset).to be_nil
    end
  end

  describe 'Rails-friendly methods' do
    let(:usage) { described_class.new('pro', 750, 1000, 250, '2024-12-01T10:30:00') }

    describe '#nearly_exhausted?' do
      it 'aliases quota_nearly_exhausted?' do
        expect(usage.nearly_exhausted?).to eq(usage.quota_nearly_exhausted?)
      end
    end

    describe '#exhausted?' do
      it 'aliases quota_exhausted?' do
        expect(usage.exhausted?).to eq(usage.quota_exhausted?)
      end
    end

    describe '#usage_status' do
      it 'returns "light" for low usage' do
        light_usage = described_class.new('pro', 200, 1000, 800, '')
        expect(light_usage.usage_status).to eq('light')
      end

      it 'returns "moderate" for moderate usage' do
        moderate_usage = described_class.new('pro', 600, 1000, 400, '')
        expect(moderate_usage.usage_status).to eq('moderate')
      end

      it 'returns "nearly_exhausted" for high usage' do
        high_usage = described_class.new('pro', 920, 1000, 80, '')
        expect(high_usage.usage_status).to eq('nearly_exhausted')
      end

      it 'returns "exhausted" when quota is exhausted' do
        exhausted_usage = described_class.new('pro', 1000, 1000, 0, '')
        expect(exhausted_usage.usage_status).to eq('exhausted')
      end
    end
  end

  describe '#to_h' do
    it 'converts to hash with all fields' do
      usage = described_class.new('enterprise', 2500, 5000, 2500, '2024-12-15T09:00:00')
      hash = usage.to_h
      
      expect(hash['plan']).to eq('enterprise')
      expect(hash['used']).to eq(2500)
      expect(hash['limit']).to eq(5000)
      expect(hash['remaining']).to eq(2500)
      expect(hash['reset_date']).to eq('2024-12-15T09:00:00')
      expect(hash['percentage_used']).to eq(50.0)
    end
  end

  describe '.from_hash' do
    let(:usage_data) do
      {
        'plan' => 'business',
        'used' => 1500,
        'limit' => 2000,
        'remaining' => 500,
        'reset_date' => '2024-12-20T12:00:00'
      }
    end

    it 'creates instance from hash with string keys' do
      usage = described_class.from_hash(usage_data)
      
      expect(usage).to be_a(described_class)
      expect(usage.plan).to eq('business')
      expect(usage.used).to eq(1500)
      expect(usage.limit).to eq(2000)
    end

    it 'creates instance from hash with symbol keys' do
      symbol_data = usage_data.transform_keys(&:to_sym)
      usage = described_class.from_hash(symbol_data)
      
      expect(usage.plan).to eq('business')
    end

    it 'returns new instance for nil' do
      usage = described_class.from_hash(nil)
      expect(usage).to be_a(described_class)
    end
  end

  describe '#to_s' do
    it 'returns formatted string representation' do
      usage = described_class.new('pro', 750, 1000, 250, '2024-12-01T10:30:00')
      string_repr = usage.to_s
      
      expect(string_repr).to include('UsageInfo')
      expect(string_repr).to include('plan: "pro"')
      expect(string_repr).to include('used: 750/1000')
      expect(string_repr).to include('remaining: 250')
      expect(string_repr).to include('percentage: 75.0%')
    end
  end
end