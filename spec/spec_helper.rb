require 'simplecov'
SimpleCov.start do
  add_filter '/spec/'
  add_filter '/vendor/'
end if ENV['COVERAGE']

require 'bundler/setup'
require 'mailchk'
require 'webmock/rspec'
require 'vcr'
require 'rspec/collection_matchers'

# Configure WebMock
WebMock.disable_net_connect!(allow_localhost: true)

# Configure VCR for integration tests
VCR.configure do |config|
  config.cassette_library_dir = 'spec/fixtures/vcr_cassettes'
  config.hook_into :webmock
  config.configure_rspec_metadata!
  config.filter_sensitive_data('<API_KEY>') { ENV['MAILCHK_API_KEY'] || 'test_api_key' }
end

# Suppress Ruby's default "thread terminated with exception" stderr noise.
# Threads that raise intentionally (e.g. async error-handling specs) are
# tested via Thread#value, which re-raises the exception in the caller.
Thread.report_on_exception = false

RSpec.configure do |config|
  config.expect_with :rspec do |c|
    c.syntax = :expect
  end

  config.before(:each) do
    # Reset global configuration
    Mailchk.api_key = nil
    Mailchk.base_url = 'https://api.mailchk.io/v1'
    Mailchk.timeout = 30
    Mailchk.reset_client!
  end

  # Enable flags like --only-failures and --next-failure
  config.example_status_persistence_file_path = '.rspec_status'

  # Disable RSpec exposing methods globally on Module and main
  config.disable_monkey_patching!

  config.warnings = true

  if config.files_to_run.one?
    config.default_formatter = 'doc'
  end

  config.profile_examples = 10

  config.order = :random
  Kernel.srand config.seed
end