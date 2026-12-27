require 'rack'

module CloudContext
  module Rack
    extend self

    def from_env(env)
      context = env["HTTP_#{CloudContext.http_header}"]
      return unless context

      CloudContext.update(JSON.parse(context))
    rescue JSON::ParserError => e
      report_invalid_header(e, env)
    end

    private

    # never raise because of a bad header, but do let operators know about it
    def report_invalid_header(error, env)
      if defined?(ActiveSupport::Notifications)
        ActiveSupport::Notifications.instrument(
          'cloud_context.invalid_header',
          error: error,
          env: env,
        )
      else
        warn "CloudContext: ignoring invalid #{CloudContext.http_header} header: #{error.class}"
      end

      nil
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
