require 'active_model'

module Mailchk
  module Rails
    class EmailValidator < ActiveModel::EachValidator
      def validate_each(record, attribute, value)
        return if value.blank? && options[:allow_blank]
        return if value.nil? && options[:allow_nil]

        begin
          result = Mailchk.client.validate(value)
          
          # Check if email is valid
          unless result.valid
            record.errors.add(attribute, options[:message] || result.reason || 'is not a valid email')
            return
          end

          # Check for disposable emails
          if options[:reject_disposable] && result.disposable?
            record.errors.add(attribute, options[:disposable_message] || 'cannot be a disposable email address')
          end

          # Check for scam domains
          if options[:reject_scam] && result.scam_domain?
            record.errors.add(attribute, options[:scam_message] || 'cannot be from a scam domain')
          end

          # Check risk level
          if options[:max_risk] && risk_level_numeric(result.risk_score) > risk_level_numeric(options[:max_risk])
            record.errors.add(attribute, options[:risk_message] || "has too high risk level (#{result.risk_score})")
          end

          # Check deliverability score
          min_deliverability = options[:min_deliverability] || 0
          if result.deliverability_score < min_deliverability
            record.errors.add(attribute, options[:deliverability_message] || "has low deliverability score (#{result.deliverability_score})")
          end

        rescue Mailchk::Error => e
          # Handle API errors gracefully
          if options[:fail_on_api_error]
            record.errors.add(attribute, "validation service error: #{e.message}")
          else
            # Log the error but don't fail validation
            Rails.logger.warn("Mailchk API error for #{value}: #{e.message}") if defined?(Rails)
          end
        end
      end

      private

      def risk_level_numeric(risk_level)
        case risk_level&.downcase
        when 'low' then 1
        when 'medium' then 2
        when 'high' then 3
        when 'critical' then 4
        else 0
        end
      end
    end

    # Convenience method for ActiveRecord models
    module Validations
      def validates_email(*attributes)
        validates_with EmailValidator, _merge_attributes(attributes)
      end
    end
  end
end

# Auto-include in ActiveRecord if available
if defined?(ActiveRecord::Base)
  ActiveRecord::Base.extend(Mailchk::Rails::Validations)
end

# Auto-include in ActiveModel if available
if defined?(ActiveModel::Validations::ClassMethods)
  ActiveModel::Validations::ClassMethods.include(Mailchk::Rails::Validations)
end