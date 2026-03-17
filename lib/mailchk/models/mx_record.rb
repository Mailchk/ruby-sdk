module Mailchk
  class MxRecord
    attr_accessor :exchange, :priority

    def initialize(exchange = '', priority = 0)
      @exchange = exchange || ''
      @priority = priority
    end

    def ==(other)
      return false unless other.is_a?(MxRecord)
      exchange == other.exchange && priority == other.priority
    end

    def eql?(other)
      self == other
    end

    def hash
      [exchange, priority].hash
    end

    def to_h
      {
        'exchange' => exchange,
        'priority' => priority
      }
    end

    def self.from_hash(hash)
      return new unless hash.is_a?(Hash)
      
      new(
        hash['exchange'] || hash[:exchange],
        hash['priority'] || hash[:priority] || 0
      )
    end

    def to_s
      "MxRecord(exchange: #{exchange.inspect}, priority: #{priority})"
    end
  end
end