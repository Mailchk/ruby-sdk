module Mailchk
  class BulkValidationResult
    attr_reader :total, :valid, :invalid, :disposable, :results

    def initialize(data = {})
      @results   = parse_results(data['results'] || data[:results] || [])
      # Counts are derived from results — never deserialised from the response body.
      @total     = @results.length
      @valid     = @results.count(&:valid)
      @invalid   = @results.count { |r| !r.valid }
      @disposable = @results.count(&:disposable)
    end

    # -----------------------------------------------------------------
    # Spec-required helper methods
    # -----------------------------------------------------------------

    def get_valid_percentage
      return 0.0 if total.zero?
      (valid.to_f / total * 100).round(2)
    end

    def get_disposable_percentage
      return 0.0 if total.zero?
        (disposable.to_f / total * 100).round(2)
    end

    # -----------------------------------------------------------------
    # Ruby-idiomatic aliases
    # -----------------------------------------------------------------

    def valid_percentage
      get_valid_percentage
    end

    def invalid_percentage
      return 0.0 if total.zero?
      (invalid.to_f / total * 100).round(2)
    end

    def disposable_percentage
      get_disposable_percentage
    end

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
        'total'      => total,
        'valid'      => valid,
        'invalid'    => invalid,
        'disposable' => disposable,
        'results'    => results.map(&:to_h)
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
        result.is_a?(ValidationResult) ? result : ValidationResult.from_hash(result)
      end
    end
  end
end
