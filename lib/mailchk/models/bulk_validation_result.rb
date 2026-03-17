module Mailchk
  class BulkValidationResult
    attr_accessor :total, :valid, :invalid, :disposable, :results

    def initialize(data = {})
      @total = data['total'] || data[:total] || 0
      @valid = data['valid'] || data[:valid] || 0
      @invalid = data['invalid'] || data[:invalid] || 0
      @disposable = data['disposable'] || data[:disposable] || 0
      @results = parse_results(data['results'] || data[:results] || [])
    end

    def valid_percentage
      return 0.0 if total.zero?
      (valid.to_f / total * 100).round(2)
    end

    def invalid_percentage
      return 0.0 if total.zero?
      (invalid.to_f / total * 100).round(2)
    end

    def disposable_percentage
      return 0.0 if total.zero?
      (disposable.to_f / total * 100).round(2)
    end

    # Rails-friendly methods
    def valid_emails
      results.select(&:valid)
    end

    def invalid_emails
      results.reject(&:valid)
    end

    def disposable_emails
      results.select(&:disposable?)
    end

    def safe_emails
      results.select(&:safe?)
    end

    def high_risk_emails
      results.select(&:high_risk?)
    end

    def to_h
      {
        'total' => total,
        'valid' => valid,
        'invalid' => invalid,
        'disposable' => disposable,
        'results' => results.map(&:to_h)
      }
    end

    def self.from_hash(hash)
      return new unless hash.is_a?(Hash)
      new(hash)
    end

    private

    def parse_results(results)
      return [] unless results.is_a?(Array)
      
      results.map do |result|
        if result.is_a?(ValidationResult)
          result
        else
          ValidationResult.from_hash(result)
        end
      end
    end
  end
end