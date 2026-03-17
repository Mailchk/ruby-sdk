# Mailchk Ruby Gem

Official Ruby gem for the [Mailchk](https://mailchk.io) email validation API.

[![Gem Version](https://badge.fury.io/rb/mailchk.svg)](https://badge.fury.io/rb/mailchk)
[![Build Status](https://github.com/mailchk/mailchk-ruby/workflows/CI/badge.svg)](https://github.com/mailchk/mailchk-ruby/actions)
[![License](https://img.shields.io/github/license/mailchk/mailchk-ruby.svg)](LICENSE)

## Installation

Add this line to your application's Gemfile:

```ruby
gem 'mailchk'
```

And then execute:

```bash
bundle install
```

Or install it yourself:

```bash
gem install mailchk
```

## Quick Start

```ruby
require 'mailchk'

# Configure the client
Mailchk.configure do |config|
  config.api_key = 'your-api-key'
end

# Validate an email
result = Mailchk.client.validate('user@example.com')

if result.safe?
  puts "Email is safe to use!"
else
  puts "Email rejected: #{result.reason}"
end
```

## Features

- **Email Validation** - Check if emails are valid and deliverable
- **Disposable Detection** - Detect temporary/disposable email providers
- **Scam Domain Detection** - Identify known scam and fraud domains
- **Risk Scoring** - Get risk assessment (low, medium, high, critical) with detailed risk factors
- **Deliverability Scoring** - Get a 0-100 deliverability score for each email
- **MX Validation** - Verify domain mail server records and detect blacklisted MX hosts
- **SPF & DMARC Checks** - Verify domain email authentication records
- **Email Normalization** - Get the canonical form of an email address
- **Alias Detection** - Detect plus addressing, dot variations, subdomain addressing, and provider aliases
- **Typo Suggestions** - Get "did you mean" suggestions for misspelled domains
- **Bulk Validation** - Validate up to 100 emails per request
- **Rails Integration** - Built-in ActiveRecord validators and Rails generators
- **Thread Safe** - Safe for use in multi-threaded environments

## Usage

### Basic Validation

```ruby
require 'mailchk'

# Global configuration
Mailchk.configure do |config|
  config.api_key = 'your-api-key'
  config.timeout = 30  # optional
end

# Validate an email
result = Mailchk.client.validate('test@gmail.com')

puts "Valid: #{result.valid}"
puts "Disposable: #{result.disposable?}"
puts "Risk Score: #{result.risk_score}"
puts "Risk Factors: #{result.risk_factors.join(', ')}"
puts "Deliverability: #{result.deliverability_score}/100"
puts "SPF: #{result.spf}"
puts "DMARC: #{result.dmarc}"
puts "Provider: #{result.email_provider}"
puts "Normalized: #{result.normalized_email}"
```

### Manual Client Creation

```ruby
# Create client manually
client = Mailchk::Client.new('your-api-key')

# Or with custom options
client = Mailchk::Client.new(
  'your-api-key',
  base_url: 'https://api.mailchk.io/v1',
  timeout: 45
)

result = client.validate('user@example.com')
```

### Quick Checks

```ruby
client = Mailchk.client

# Simple boolean checks
puts client.valid?('user@gmail.com')           # => true
puts client.disposable?('user@tempmail.com')   # => true
puts client.safe?('user@example.com')          # => true/false
puts client.high_risk?('user@example.com')     # => true/false

# Get specific values
puts client.risk_score('user@example.com')         # => "low"
puts client.deliverability_score('user@example.com') # => 85
puts client.deliverable?('user@example.com', 80)     # => true (with threshold)
```

### Bulk Validation

```ruby
emails = [
  'user1@gmail.com',
  'user2@tempmail.com',
  'invalid-email',
  'user3@company.com'
]

result = Mailchk.client.validate_bulk(emails)

puts "Total: #{result.total}"
puts "Valid: #{result.valid}"
puts "Invalid: #{result.invalid}"
puts "Disposable: #{result.disposable}"
puts "Valid %: #{result.valid_percentage}%"

# Filter results
valid_emails = result.valid_emails
safe_emails = result.safe_emails
risky_emails = result.high_risk_emails

result.results.each do |email_result|
  status = email_result.safe? ? 'SAFE' : 'RISKY'
  puts "#{email_result.email}: #{status} (#{email_result.risk_score})"
end
```

### Check Usage

```ruby
usage = Mailchk.client.usage

puts "Plan: #{usage.plan}"
puts "Used: #{usage.used}/#{usage.limit}"
puts "Remaining: #{usage.remaining}"
puts "Usage: #{usage.percentage_used}%"
puts "Status: #{usage.usage_status}"  # light, moderate, nearly_exhausted, exhausted
puts "Resets: #{usage.reset_date}"

if usage.nearly_exhausted?
  puts "Warning: Quota nearly exhausted!"
end
```

## Rails Integration

### Installation with Rails

Run the generator to create configuration:

```bash
rails generate mailchk:install
```

This creates `config/initializers/mailchk.rb`:

```ruby
# config/initializers/mailchk.rb
Mailchk.configure do |config|
  # Get API key from Rails credentials or environment variable
  config.api_key = Rails.application.credentials.dig(:mailchk, :api_key) || ENV['MAILCHK_API_KEY']
  
  # Optional: customize the API base URL
  # config.base_url = 'https://api.mailchk.io/v1'
  
  # Optional: customize the timeout
  # config.timeout = 30
end
```

### ActiveRecord Validation

```ruby
class User < ApplicationRecord
  # Basic email validation
  validates_email :email
  
  # Advanced validation with options
  validates_email :email,
                  reject_disposable: true,
                  reject_scam: true,
                  max_risk: 'medium',
                  min_deliverability: 70,
                  allow_blank: true
  
  # Custom error messages
  validates_email :email,
                  message: 'is not a valid email address',
                  disposable_message: 'cannot be a disposable email',
                  scam_message: 'cannot be from a suspicious domain',
                  risk_message: 'has too high risk level',
                  deliverability_message: 'has poor deliverability'
end
```

### Validation Options

- `reject_disposable: true` - Reject disposable/temporary emails
- `reject_scam: true` - Reject emails from known scam domains
- `max_risk: 'medium'` - Maximum allowed risk level (low, medium, high, critical)
- `min_deliverability: 70` - Minimum deliverability score (0-100)
- `fail_on_api_error: false` - Whether to fail validation on API errors (default: false)
- `allow_blank: true` - Allow blank values
- `allow_nil: true` - Allow nil values

### Rails Usage in Controllers

```ruby
class UsersController < ApplicationController
  def create
    @user = User.new(user_params)
    
    # Additional manual validation if needed
    if params[:email].present?
      result = Mailchk.client.validate(params[:email])
      
      unless result.safe?
        @user.errors.add(:email, "Email validation failed: #{result.reason}")
      end
    end
    
    if @user.save
      redirect_to @user
    else
      render :new
    end
  end
  
  private
  
  def user_params
    params.require(:user).permit(:name, :email)
  end
end
```

### Background Jobs

```ruby
class EmailValidationJob < ApplicationJob
  queue_as :default
  
  def perform(email)
    result = Mailchk.client.validate(email)
    
    # Update user record, send notifications, etc.
    user = User.find_by(email: email)
    user.update(
      email_valid: result.valid,
      email_risk_score: result.risk_score,
      email_deliverability: result.deliverability_score
    )
  end
end
```

## Error Handling

```ruby
begin
  result = Mailchk.client.validate('user@example.com')
rescue Mailchk::AuthenticationError
  puts "Invalid API key"
rescue Mailchk::RateLimitError => e
  puts "Rate limited. Retry after #{e.retry_after} seconds"
rescue Mailchk::ValidationError => e
  puts "Invalid request: #{e.message}"
rescue Mailchk::ServerError => e
  puts "Server error: #{e.message}"
rescue Mailchk::ConnectionError => e
  puts "Connection failed: #{e.message}"
rescue Mailchk::TimeoutError => e
  puts "Request timed out: #{e.message}"
rescue Mailchk::Error => e
  puts "General error: #{e.message}"
end
```

## ValidationResult Properties

| Property | Type | Description |
|----------|------|-------------|
| `email` | String | The validated email address |
| `domain` | String | The email domain |
| `valid` | Boolean | Whether the email is valid |
| `disposable` | Boolean | Whether it's a disposable/temporary email |
| `scam_domain` | Boolean | Whether the domain is a known scam domain |
| `mx_exists` | Boolean | Whether the domain has MX records |
| `mx_records` | Array<MxRecord> | MX records with exchange and priority |
| `blacklisted_mx` | Boolean | Whether MX host is on a blacklist |
| `free_email` | Boolean | Whether it's a free email provider (Gmail, Yahoo, etc.) |
| `did_you_mean` | String | Suggested correction for misspelled domains |
| `risk_score` | String | Risk level: `low`, `medium`, `high`, or `critical` |
| `risk_factors` | Array<String> | Specific reasons contributing to the risk score |
| `reason` | String | Reason if the email is invalid |
| `email_provider` | String | Identified email provider name |
| `deliverability_score` | Integer | Deliverability score from 0-100 |
| `spf` | String | SPF record status: `pass`, `fail`, or `none` |
| `dmarc` | String | DMARC record status: `pass`, `fail`, or `none` |
| `normalized_email` | String | Canonical/normalized form of the email |
| `is_aliased` | Boolean | Whether the email uses an alias |
| `alias_type` | String | Alias type: `plus_addressing`, `dot_variation`, `subdomain_addressing`, or `provider_alias` |

### Helper Methods

```ruby
result = Mailchk.client.validate('user@example.com')

# Check if safe to use (valid and not high risk)
puts result.safe?

# Check if high risk
puts result.high_risk?

# Check deliverability (default threshold: 50)
puts result.deliverable?
puts result.deliverable?(80)  # Custom threshold

# Check SPF and DMARC authentication
puts result.valid_auth?

# Rails-friendly boolean methods
puts result.disposable?
puts result.scam_domain?
puts result.free_email?
puts result.aliased?
```

## Configuration

### Environment Variables

```bash
export MAILCHK_API_KEY="your-api-key"
```

### Rails Credentials

```bash
rails credentials:edit
```

```yaml
mailchk:
  api_key: your-api-key
```

### Manual Configuration

```ruby
Mailchk.configure do |config|
  config.api_key = 'your-api-key'
  config.base_url = 'https://api.mailchk.io/v1'  # Optional
  config.timeout = 30                            # Optional (seconds)
end
```

## Thread Safety

The Mailchk client is thread-safe. You can safely use it in multi-threaded environments:

```ruby
# In a Rails application or multi-threaded environment
threads = 10.times.map do |i|
  Thread.new do
    result = Mailchk.client.validate("user#{i}@example.com")
    puts "Thread #{i}: #{result.valid}"
  end
end

threads.each(&:join)
```

## Development

After checking out the repo, run:

```bash
bundle install
```

Run the tests:

```bash
bundle exec rspec
```

Run RuboCop:

```bash
bundle exec rubocop
```

Generate documentation:

```bash
bundle exec yard doc
```

## Requirements

- Ruby 2.7.0 or higher
- Valid Mailchk API key ([Get one free](https://mailchk.io))

## Dependencies

- `net-http` (~> 0.1) - HTTP client
- `json` (~> 2.0) - JSON parsing

## Contributing

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -am 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## License

This gem is licensed under the MIT License. See [LICENSE](LICENSE) for details.

## Support

- **Documentation**: https://mailchk.io/docs
- **Email**: support@mailchk.io
- **Issues**: https://github.com/mailchk/mailchk-ruby/issues

## Changelog

### 1.0.0

- Initial release
- Full email validation API support
- Rails integration with ActiveRecord validators
- Bulk validation support
- Comprehensive error handling
- Thread-safe design
- Rails generators for easy setup