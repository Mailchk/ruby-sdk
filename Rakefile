require "bundler/gem_tasks"
require "rspec/core/rake_task"
require "rubocop/rake_task"

RSpec::Core::RakeTask.new(:spec)
RuboCop::RakeTask.new

task :default => [:rubocop, :spec]

desc "Run tests and generate coverage report"
task :coverage do
  ENV['COVERAGE'] = 'true'
  Rake::Task[:spec].invoke
end

desc "Generate YARD documentation"
task :doc do
  sh "yard doc"
end

desc "Check gem build"
task :build_check do
  sh "gem build mailchk.gemspec"
end