require 'rails/railtie'

module Mailchk
  module Rails
    class Railtie < ::Rails::Railtie
      config.mailchk = ActiveSupport::OrderedOptions.new

      initializer 'mailchk.configure' do |app|
        Mailchk.configure do |config|
          config.api_key = app.config.mailchk.api_key if app.config.mailchk.api_key
          config.base_url = app.config.mailchk.base_url if app.config.mailchk.base_url
          config.timeout = app.config.mailchk.timeout if app.config.mailchk.timeout
        end
      end

      generators do
        require_relative 'generators/mailchk/install_generator'
      end
    end
  end
end