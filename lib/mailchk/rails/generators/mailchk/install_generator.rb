require 'rails/generators'

module Mailchk
  module Generators
    class InstallGenerator < Rails::Generators::Base
      desc "Install Mailchk configuration"
      
      def create_initializer
        create_file "config/initializers/mailchk.rb", initializer_content
      end

      def create_credentials
        if Rails.application.respond_to?(:credentials)
          say "Please add your Mailchk API key to Rails credentials:"
          say "rails credentials:edit"
          say ""
          say "mailchk:"
          say "  api_key: your_api_key_here"
          say ""
        else
          say "Please add MAILCHK_API_KEY to your environment variables"
        end
      end

      private

      def initializer_content
        <<~RUBY
          # Mailchk configuration
          Mailchk.configure do |config|
            # Get API key from Rails credentials or environment variable
            config.api_key = Rails.application.credentials.dig(:mailchk, :api_key) || ENV['MAILCHK_API_KEY']
            
            # Optional: customize the API base URL (default: 'https://api.mailchk.io/v1')
            # config.base_url = 'https://api.mailchk.io/v1'
            
            # Optional: customize the timeout in seconds (default: 30)
            # config.timeout = 30
          end

          # Validate configuration in production
          if Rails.env.production? && Mailchk.api_key.nil?
            raise Mailchk::ConfigurationError, "Mailchk API key is required in production"
          end
        RUBY
      end
    end
  end
end