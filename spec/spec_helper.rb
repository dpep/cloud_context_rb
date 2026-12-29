require 'base64'
require 'benchmark'
require 'bigdecimal'
require 'logger'
require 'mutex_m'
require 'debug'
require 'faraday'
require 'faraday/rack'
require 'ice_age'
require 'rack/test'
require 'rails'
require 'rspec'
require 'rspec/matchers/fail_matchers'
require 'rspec/notifications'
require 'simplecov'


ENV['RACK_ENV'] = ENV['RAILS_ENV'] = (
  ENV['RACK_ENV'] || ENV['RAILS_ENV'] || 'test'
)

SimpleCov.start do
  skip '/spec/'
end

if ENV['CI'] == 'true' || ENV['CODECOV_TOKEN']
  require 'simplecov_json_formatter'
  SimpleCov.formatter = SimpleCov::Formatter::JSONFormatter
end

# load this gem
gem_name = Dir.glob('*.gemspec')[0].split('.')[0]
require gem_name

RSpec.configure do |config|
  # allow 'fit' examples
  config.filter_run_when_matching :focus

  config.mock_with :rspec do |mocks|
    # verify existence of stubbed methods
    mocks.verify_partial_doubles = true
  end

  config.include Rack::Test::Methods
  config.include RSpec::Matchers::FailMatchers

  config.before { CloudContext::RSpec.enable }
end

Dir['./spec/support/**/*.rb'].sort.each { |f| require f }
