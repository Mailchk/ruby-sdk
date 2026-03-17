require 'spec_helper'

RSpec.describe Mailchk::MxRecord do
  describe '#initialize' do
    it 'initializes with exchange and priority' do
      record = described_class.new('mail.example.com', 10)
      
      expect(record.exchange).to eq('mail.example.com')
      expect(record.priority).to eq(10)
    end

    it 'initializes with defaults' do
      record = described_class.new
      
      expect(record.exchange).to eq('')
      expect(record.priority).to eq(0)
    end

    it 'handles nil exchange gracefully' do
      record = described_class.new(nil, 20)
      
      expect(record.exchange).to eq('')
      expect(record.priority).to eq(20)
    end
  end

  describe '#==' do
    it 'returns true for records with same values' do
      record1 = described_class.new('mail.example.com', 10)
      record2 = described_class.new('mail.example.com', 10)
      
      expect(record1 == record2).to be true
    end

    it 'returns false for records with different exchange' do
      record1 = described_class.new('mail1.example.com', 10)
      record2 = described_class.new('mail2.example.com', 10)
      
      expect(record1 == record2).to be false
    end

    it 'returns false for records with different priority' do
      record1 = described_class.new('mail.example.com', 10)
      record2 = described_class.new('mail.example.com', 20)
      
      expect(record1 == record2).to be false
    end

    it 'returns false when comparing with non-MxRecord' do
      record = described_class.new('mail.example.com', 10)
      
      expect(record == 'not an mx record').to be false
    end
  end

  describe '#eql?' do
    it 'behaves the same as ==' do
      record1 = described_class.new('mail.example.com', 10)
      record2 = described_class.new('mail.example.com', 10)
      
      expect(record1.eql?(record2)).to be true
      expect(record1.eql?(record2)).to eq(record1 == record2)
    end
  end

  describe '#hash' do
    it 'returns same hash for equal records' do
      record1 = described_class.new('mail.example.com', 10)
      record2 = described_class.new('mail.example.com', 10)
      
      expect(record1.hash).to eq(record2.hash)
    end

    it 'returns different hash for different records' do
      record1 = described_class.new('mail1.example.com', 10)
      record2 = described_class.new('mail2.example.com', 10)
      
      expect(record1.hash).not_to eq(record2.hash)
    end

    it 'allows use in hash collections' do
      record1 = described_class.new('mail.example.com', 10)
      record2 = described_class.new('mail.example.com', 10)
      
      hash = { record1 => 'value' }
      expect(hash[record2]).to eq('value')
    end
  end

  describe '#to_h' do
    it 'converts to hash format' do
      record = described_class.new('mx.google.com', 5)
      hash = record.to_h
      
      expect(hash).to eq({
        'exchange' => 'mx.google.com',
        'priority' => 5
      })
    end

    it 'handles empty exchange' do
      record = described_class.new('', 0)
      hash = record.to_h
      
      expect(hash['exchange']).to eq('')
      expect(hash['priority']).to eq(0)
    end
  end

  describe '.from_hash' do
    it 'creates record from hash with string keys' do
      hash = {
        'exchange' => 'mail.example.com',
        'priority' => 15
      }
      
      record = described_class.from_hash(hash)
      
      expect(record).to be_a(described_class)
      expect(record.exchange).to eq('mail.example.com')
      expect(record.priority).to eq(15)
    end

    it 'creates record from hash with symbol keys' do
      hash = {
        exchange: 'mail.example.com',
        priority: 15
      }
      
      record = described_class.from_hash(hash)
      
      expect(record.exchange).to eq('mail.example.com')
      expect(record.priority).to eq(15)
    end

    it 'handles missing keys gracefully' do
      hash = { 'exchange' => 'mail.example.com' }
      
      record = described_class.from_hash(hash)
      
      expect(record.exchange).to eq('mail.example.com')
      expect(record.priority).to eq(0)
    end

    it 'returns new instance for nil' do
      record = described_class.from_hash(nil)
      
      expect(record).to be_a(described_class)
      expect(record.exchange).to eq('')
      expect(record.priority).to eq(0)
    end

    it 'returns new instance for non-hash' do
      record = described_class.from_hash('not a hash')
      
      expect(record).to be_a(described_class)
    end
  end

  describe '#to_s' do
    it 'returns string representation' do
      record = described_class.new('mx.google.com', 5)
      string_repr = record.to_s
      
      expect(string_repr).to include('MxRecord')
      expect(string_repr).to include('mx.google.com')
      expect(string_repr).to include('5')
    end

    it 'handles empty exchange' do
      record = described_class.new('', 0)
      string_repr = record.to_s
      
      expect(string_repr).to include('MxRecord')
    end
  end

  describe 'edge cases' do
    it 'handles very high priority values' do
      record = described_class.new('backup.example.com', 65535)
      
      expect(record.priority).to eq(65535)
      expect(record.to_h['priority']).to eq(65535)
    end

    it 'handles negative priority values' do
      record = described_class.new('mail.example.com', -1)
      
      expect(record.priority).to eq(-1)
    end

    it 'handles very long exchange names' do
      long_exchange = 'very-long-mail-server-hostname.subdomain.example.com'
      record = described_class.new(long_exchange, 10)
      
      expect(record.exchange).to eq(long_exchange)
    end

    it 'works correctly in arrays and sets' do
      record1 = described_class.new('mail.example.com', 10)
      record2 = described_class.new('mail.example.com', 10)
      record3 = described_class.new('backup.example.com', 20)
      
      array = [record1, record2, record3]
      unique_records = array.uniq
      
      expect(unique_records).to have(2).items
      expect(unique_records).to include(record1)
      expect(unique_records).to include(record3)
    end
  end
end