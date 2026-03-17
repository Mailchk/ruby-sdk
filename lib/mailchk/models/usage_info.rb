require 'time'

module Mailchk
  class UsageInfo
    attr_accessor :plan, :used, :limit, :remaining, :reset_date

    def initialize(plan = '', used = 0, limit = 0, remaining = 0, reset_date = '')
      @plan = plan || ''
      @used = used || 0
      @limit = limit || 0
      @remaining = remaining || 0
      @reset_date = reset_date || ''
    end

    def percentage_used
      return 0.0 if limit.zero?
      (used.to_f / limit * 100).round(2)
    end

    def quota_nearly_exhausted?(threshold = 90.0)
      percentage_used > threshold
    end

    def quota_exhausted?
      remaining <= 0
    end

    def reset_date_time
      return nil if reset_date.empty?
      Time.parse(reset_date)
    rescue ArgumentError, TypeError
      nil
    end

    def days_until_reset
      reset_time = reset_date_time
      return nil unless reset_time
      
      ((reset_time - Time.now) / (24 * 60 * 60)).ceil
    end

    # Rails-friendly methods
    def nearly_exhausted?
      quota_nearly_exhausted?
    end

    def exhausted?
      quota_exhausted?
    end

    def usage_status
      if quota_exhausted?
        'exhausted'
      elsif quota_nearly_exhausted?
        'nearly_exhausted'
      elsif percentage_used > 50
        'moderate'
      else
        'light'
      end
    end

    def to_h
      {
        'plan' => plan,
        'used' => used,
        'limit' => limit,
        'remaining' => remaining,
        'reset_date' => reset_date,
        'percentage_used' => percentage_used
      }
    end

    def self.from_hash(hash)
      return new unless hash.is_a?(Hash)
      
      new(
        hash['plan'] || hash[:plan],
        hash['used'] || hash[:used],
        hash['limit'] || hash[:limit],
        hash['remaining'] || hash[:remaining],
        hash['reset_date'] || hash[:reset_date]
      )
    end

    def to_s
      "UsageInfo(plan: #{plan.inspect}, used: #{used}/#{limit}, " \
      "remaining: #{remaining}, percentage: #{percentage_used}%)"
    end
  end
end