# frozen_string_literal: true

module RecordingStudioDashboard
  class WidgetFragment
    def self.key(widget:, context:, actor:)
      version = version_for(widget, context)
      return if version.nil?

      [
        "recording_studio_dashboard/widget",
        widget.widget,
        widget.id,
        version,
        actor_key(actor),
        root_key(context)
      ]
    end

    def self.read(controller, key)
      return if key.nil? || controller.nil?
      return unless controller.respond_to?(:read_fragment)

      controller.read_fragment(key)
    end

    def self.write(controller, key, markup, expires_in:)
      return if key.nil? || controller.nil?
      return unless controller.respond_to?(:write_fragment)

      duration = expires_in || Configuration::DEFAULT_WIDGET_CACHE_EXPIRES_IN
      controller.write_fragment(key, markup, expires_in: duration)
    end

    def self.expires_in(widget:, context:)
      component_expires_in(widget, context) ||
        RecordingStudioDashboard.configuration.widget_cache_expires_in ||
        Configuration::DEFAULT_WIDGET_CACHE_EXPIRES_IN
    end

    def self.version_for(widget, context)
      return unless widget.component.respond_to?(:cache_key)

      version = widget.component.cache_key(context, widget.config)
      return if version.nil? || version == false
      return if version.respond_to?(:empty?) && version.empty?

      version
    end

    def self.actor_key(actor)
      return "none" if actor.nil?
      return "#{actor.class.name}/#{actor.id}" if actor.respond_to?(:id)

      actor.to_s
    end

    def self.root_key(context)
      recording = root_recording(context)
      return "none" if recording.nil?
      return "#{recording.class.name}/#{recording.id}" if recording.respond_to?(:id)

      recording.to_s
    end

    def self.root_recording(context)
      return context.root_recording if context.respond_to?(:root_recording)
      return context.root if context.respond_to?(:root)

      nil
    end

    def self.component_expires_in(widget, context)
      component = widget.component
      return unless component.respond_to?(:cache_expires_in)

      component.cache_expires_in(context, widget.config)
    end
    private_class_method :version_for, :actor_key, :root_key, :root_recording, :component_expires_in
  end
end
