# frozen_string_literal: true

module RecordingStudioDashboard
  class WidgetPreparer
    def self.call(type:, placement:, context:)
      new(type, placement, context).call
    end

    def initialize(type, placement, context)
      @type = type
      @placement = placement
      @context = context
    end

    def call
      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      result = build
      log_prepare(started)
      result
    end

    private

    def build
      return Preparation.content(@placement.config) unless @type.component.respond_to?(:prepare)

      result = @type.component.prepare(@context, @placement.config)
      return result if result.is_a?(Preparation)

      raise TypeError, "#{@type.component} prepare returned #{result.class}"
    end

    def log_prepare(started)
      return unless defined?(Rails) && Rails.respond_to?(:logger) && Rails.logger.respond_to?(:info)

      elapsed = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started) * 1000).round(1)
      Rails.logger.info("[RecordingStudioDashboard] prepare #{@placement.id} #{elapsed}ms")
    end
  end
end
