require 'open3'
require 'rbconfig'

describe 'requiring a single file' do
  # a fresh process, since this one has already loaded everything
  {
    'cloud_context' => [],
    'cloud_context/faraday' => [],
    'cloud_context/rack' => [],
    'cloud_context/rails' => %w[logger rails],
    'cloud_context/rspec' => [],
    'cloud_context/sidekiq' => [],
  }.each do |file, dependencies|
    it "works for #{file}" do
      requires = [*dependencies, file].map { |name| "-r#{name}" }
      output, status = Open3.capture2e(
        RbConfig.ruby, '-Ilib', *requires, '-e', 'CloudContext["abc"] = 123',
      )

      expect(status).to be_success, output
    end
  end
end
