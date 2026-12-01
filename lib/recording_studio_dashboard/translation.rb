# frozen_string_literal: true

module RecordingStudioDashboard
  # Visitor copy is a translation key. Registration stores the key.
  # I18n.t runs at render time so the text follows the request locale.
  module Translation
    ROWS_EMPTY = "recording_studio_dashboard.rows.empty"
    WIDGETS_EMPTY = "recording_studio_dashboard.widgets.empty"
    WIDGETS_ERROR = "recording_studio_dashboard.widgets.error"

    SYMBOL_KEY = /\A[a-z0-9_]+(?:\.[a-z0-9_]+)*\z/
    STRING_KEY = /\A[a-z0-9_]+(?:\.[a-z0-9_]+)+\z/

    class << self
      def key!(value, field, allow_nil: true)
        return if value.nil? && allow_nil

        normalized = normalize(value)
        return normalized if normalized

        raise ArgumentError, "#{field} must be a translation key (Symbol or dotted String), got #{value.inspect}"
      end

      def text(key)
        return if key.blank?

        I18n.t(key, raise: raise_missing?)
      end

      private

      def normalize(value)
        case value
        when Symbol
          name = value.name
          name if SYMBOL_KEY.match?(name)
        when String
          value if STRING_KEY.match?(value)
        end
      end

      def raise_missing?
        return false unless defined?(Rails) && Rails.respond_to?(:env)

        env = Rails.env
        env.respond_to?(:local?) && env.local?
      end
    end
  end
end
