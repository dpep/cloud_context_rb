require 'rack'
require 'cloud_context'

module CloudContext
  module Rack
    extend self

    def from_env(env)
      value = env["HTTP_#{CloudContext.http_header}"]
      CloudContext.update_from_json(value) if value
    end

    class Adapter
      def initialize(app)
        @app = app
      end

      def call(env)
        CloudContext.contextualize do
          CloudContext::Rack.from_env(env)

          @app.call(env)
        end
      end
    end
  end
end
