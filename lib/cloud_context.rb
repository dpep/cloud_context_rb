require 'cloud_context/version'

module CloudContext
  extend self

  autoload :Faraday, 'cloud_context/faraday'
  autoload :Rack, 'cloud_context/rack'
  autoload :Rails, 'cloud_context/rails'
  autoload :RSpec, 'cloud_context/rspec'
  autoload :Sidekiq, 'cloud_context/sidekiq'

  def [](key)
    context[normalize_key(key)]
  end

  def []=(key, value)
    if value.nil?
      delete(key)
      nil
    else
      self.context = context.merge(normalize_key(key) => normalize_value(value))
      value
    end
  end

  def clear
    self.context = {}
  end

  def delete(key)
    value = self[key]
    self.context = context.except(normalize_key(key))
    value
  end

  def each(&block)
    context.each(&block)
  end

  def empty?
    context.empty?
  end

  def fetch(key, *args, &block)
    context.fetch(normalize_key(key), *args, &block)
  end

  def keys
    context.keys
  end

  def to_h
    context.dup
  end

  def update(*hashes)
    hashes.each do |hash|
      hash.each do |key, value|
        # normalize
        self[key] = value
      end
    end

    self
  end

  def values
    context.values
  end

  def size
    context.size
  end

  def bytesize
    empty? ? 0 : JSON.generate(context).bytesize
  end

  # config
  attr_reader :http_header

  @http_header = 'X_CLOUD_CONTEXT'
  def http_header=(header)
    @http_header = header.upcase.tr('-', '_')
  end

  def contextualize(&block)
    previous = Fiber[:cloud_context]
    self.context = {}

    yield
  ensure
    Fiber[:cloud_context] = previous
  end

  private

  # Fiber storage is inherited by child fibers, but also by new threads.
  # Ignore what another thread has set, otherwise a pooled thread would hold
  # on to the context of whichever request started it.
  def context
    thread_id, data = Fiber[:cloud_context]
    thread_id == Thread.current.object_id ? data : {}
  end

  # Child fibers inherit the same object, so replace it instead of changing it.
  def context=(data)
    Fiber[:cloud_context] = [Thread.current.object_id, data.freeze]
  end

  def normalize_key(key)
    key.to_s
  end

  def normalize_value(value)
    serialized = JSON.generate(value)
    if JSON.parse(serialized) != value
      raise ArgumentError, "will not be deserialized properly: #{value}"
    end

    value
  rescue JSON::ParserError
    raise ArgumentError, "can not be serialized: #{value}"
  end
end
