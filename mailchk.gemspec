require_relative 'lib/mailchk/version'

Gem::Specification.new do |spec|
  spec.name          = "mailchk"
  spec.version       = Mailchk::VERSION
  spec.authors       = ["Mailchk"]
  spec.email         = ["support@mailchk.io"]

  spec.summary       = "Official Ruby gem for the Mailchk email validation API"
  spec.description   = "Ruby gem for validating email addresses using the Mailchk API. Perfect for Rails applications with user registration, newsletter signups, and email validation workflows."
  spec.homepage      = "https://github.com/mailchk/mailchk-ruby"
  spec.license       = "MIT"

  spec.required_ruby_version = ">= 2.7.0"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "https://github.com/mailchk/mailchk-ruby"
  spec.metadata["changelog_uri"] = "https://github.com/mailchk/mailchk-ruby/blob/main/CHANGELOG.md"
  spec.metadata["documentation_uri"] = "https://mailchk.io/docs/ruby"
  spec.metadata["bug_tracker_uri"] = "https://github.com/mailchk/mailchk-ruby/issues"

  # Specify which files should be added to the gem when it is released.
  spec.files = Dir["lib/**/*", "README.md", "LICENSE", "CHANGELOG.md"]
  spec.bindir = "exe"
  spec.executables = spec.files.grep(%r{\Aexe/}) { |f| File.basename(f) }
  spec.require_paths = ["lib"]

  # Runtime dependencies
  spec.add_dependency "net-http", "~> 0.1"
  spec.add_dependency "json", "~> 2.0"

  # Development dependencies
  spec.add_development_dependency "bundler", "~> 2.0"
  spec.add_development_dependency "rake", "~> 13.0"
  spec.add_development_dependency "rspec", "~> 3.0"
  spec.add_development_dependency "webmock", "~> 3.0"
  spec.add_development_dependency "vcr", "~> 6.0"
  spec.add_development_dependency "rubocop", "~> 1.0"
  spec.add_development_dependency "yard", "~> 0.9"
  # spec.add_development_dependency "rails", ">= 6.0"  # Optional — needed only for Rails integration
end