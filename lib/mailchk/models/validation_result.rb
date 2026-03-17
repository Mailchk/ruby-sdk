module Mailchk
  class ValidationResult
    attr_accessor :email, :domain, :valid, :disposable, :scam_domain, :mx_exists,
                  :mx_records, :blacklisted_mx, :free_email, :did_you_mean,
                  :risk_score, :risk_factors, :reason, :email_provider,
                  :deliverability_score, :spf, :dmarc, :normalized_email,
                  :is_aliased, :alias_type

    def initialize(data = {})
      @email               = data['email']               || data[:email]               || ''
      @domain              = data['domain']              || data[:domain]              || ''
      @valid               = data['valid']               || data[:valid]               || false
      @disposable          = data['disposable']          || data[:disposable]          || false
      @scam_domain         = data['scam_domain']         || data[:scam_domain]         || false
      @mx_exists           = data['mx_exists']           || data[:mx_exists]           || false
      @mx_records          = parse_mx_records(data['mx_records'] || data[:mx_records])
      @blacklisted_mx      = data['blacklisted_mx']      || data[:blacklisted_mx]      || false
      @free_email          = data['free_email']          || data[:free_email]          || false
      @did_you_mean        = data['did_you_mean']        || data[:did_you_mean]
      @risk_score          = data['risk_score']          || data[:risk_score]          || 'low'
      @risk_factors        = data['risk_factors']        || data[:risk_factors]        || []
      @reason              = data['reason']              || data[:reason]
      @email_provider      = data['email_provider']      || data[:email_provider]
      @deliverability_score = data['deliverability_score'] || data[:deliverability_score] || 0
      @spf                 = data['spf']                 || data[:spf]                 || 'none'
      @dmarc               = data['dmarc']               || data[:dmarc]               || 'none'
      @normalized_email    = data['normalized_email']    || data[:normalized_email]    || ''
      @is_aliased          = data['is_aliased']          || data[:is_aliased]          || false
      @alias_type          = data['alias_type']          || data[:alias_type]
    end

    # -----------------------------------------------------------------
    # Spec-required helper methods
    # -----------------------------------------------------------------

    # True when email is valid and risk level is low or medium.
    def is_safe
      valid && %w[low medium].include?(risk_score)
    end

    # True when risk level is high or critical.
    def is_high_risk
      %w[high critical].include?(risk_score)
    end

    # True when deliverability_score meets or exceeds threshold (default 50).
    def is_deliverable(threshold = 50)
      deliverability_score >= threshold
    end

    # True when both SPF and DMARC have passed.
    def has_valid_auth
      spf == 'pass' && dmarc == 'pass'
    end

    # -----------------------------------------------------------------
    # Ruby-idiomatic aliases
    # -----------------------------------------------------------------

    def safe?
      is_safe
    end

    def high_risk?
      is_high_risk
    end

    def deliverable?(threshold = 50)
      is_deliverable(threshold)
    end

    def valid_auth?
      has_valid_auth
    end

    def disposable?
      disposable
    end

    def scam_domain?
      scam_domain
    end

    def free_email?
      free_email
    end

    def aliased?
      is_aliased
    end

    def to_h
      {
        'email'               => email,
        'domain'              => domain,
        'valid'               => valid,
        'disposable'          => disposable,
        'scam_domain'         => scam_domain,
        'mx_exists'           => mx_exists,
        'mx_records'          => mx_records.map(&:to_h),
        'blacklisted_mx'      => blacklisted_mx,
        'free_email'          => free_email,
        'did_you_mean'        => did_you_mean,
        'risk_score'          => risk_score,
        'risk_factors'        => risk_factors,
        'reason'              => reason,
        'email_provider'      => email_provider,
        'deliverability_score' => deliverability_score,
        'spf'                 => spf,
        'dmarc'               => dmarc,
        'normalized_email'    => normalized_email,
        'is_aliased'          => is_aliased,
        'alias_type'          => alias_type
      }
    end

    def self.from_hash(hash)
      return new unless hash.is_a?(Hash)
      new(hash)
    end

    private

    # mx_records is omitted from the API response when empty — treat absent/null as [].
    def parse_mx_records(records)
      return [] unless records.is_a?(Array)

      records.map do |record|
        record.is_a?(MxRecord) ? record : MxRecord.from_hash(record)
      end
    end
  end
end
