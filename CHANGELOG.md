# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] - 2024-12-17

### Added

- Initial release of the Mailchk Ruby gem
- Full email validation API support
  - Single email validation via `validate(email)`
  - Bulk email validation via `validate_bulk(emails)` (up to 100 emails)
  - Usage information retrieval via `usage()`
- Comprehensive validation result models
  - `ValidationResult` with all email validation data
  - `BulkValidationResult` with aggregated statistics and filtering methods
  - `UsageInfo` with quota tracking and percentage calculations
  - `MxRecord` for MX record information
- Complete error handling hierarchy
  - `AuthenticationError` for invalid API keys
  - `RateLimitError` with retry-after information
  - `ValidationError` for request validation issues
  - `ServerError` for 5xx responses
  - `ConnectionError` for network issues
  - `TimeoutError` for request timeouts
- Rails integration features
  - `validates_email` ActiveRecord validator
  - Support for disposable email rejection
  - Risk level and deliverability scoring validation
  - Custom error messages
  - Rails generator for configuration setup (`rails generate mailchk:install`)
- Helper methods for common use cases
  - `safe?` - Check if email is valid and low risk
  - `high_risk?` - Check for high/critical risk emails
  - `deliverable?(threshold)` - Check deliverability score
  - `valid_auth?` - Check SPF and DMARC status
- Convenience client methods
  - `valid?(email)` - Quick boolean validation
  - `disposable?(email)` - Quick disposable check
  - `safe?(email)` - Quick safety check
  - `risk_score(email)` - Get risk level
  - `deliverability_score(email)` - Get deliverability score
- Thread-safe design for multi-threaded environments
- Comprehensive test suite with RSpec
  - Unit tests for all models and client methods
  - Integration tests with WebMock
  - Rails validator tests
  - Error handling tests
- Documentation and setup
  - Complete README with usage examples
  - Rails integration examples
  - Error handling documentation
  - RuboCop configuration
  - YARD documentation support

### Technical Details

- **Ruby Version**: Requires Ruby 2.7.0 or higher
- **Dependencies**: 
  - `net-http` (~> 0.1) for HTTP client
  - `json` (~> 2.0) for JSON parsing
- **Rails Support**: Compatible with Rails 6.0+
- **API Compatibility**: Full support for Mailchk API v1
- **Testing**: RSpec test suite with WebMock and VCR
- **Code Quality**: RuboCop linting and YARD documentation

[1.0.0]: https://github.com/mailchk/mailchk-ruby/releases/tag/v1.0.0