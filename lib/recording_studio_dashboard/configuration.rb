# frozen_string_literal: true

module RecordingStudioDashboard
  class Configuration
    attr_reader :hooks, :layout
    attr_accessor :context_builder, :definition_finder, :actor

    def initialize
      @hooks = RecordingStudio::Hooks.new
      @layout = nil
      @context_builder = nil
      @definition_finder = nil
      @actor = nil
    end

    def resolve_actor(controller)
      return actor.call(controller) if actor.respond_to?(:call)

      warden_user(controller) || recording_studio_actor
    end

    def build_context(definition, controller, actor)
      builder = context_builder
      if builder.nil?
        raise ArgumentError,
              "Set RecordingStudioDashboard.configuration.context_builder for lazy widget frames"
      end

      builder.call(definition: definition, controller: controller, actor: actor)
    end

    def layout=(value)
      @layout = RecordingStudio::Layout.accept(value)
    end

    def to_h
      { hooks_registered: hooks.instance_variable_get(:@registry).transform_values(&:size) }
    end

    def warden_user(controller)
      return unless controller.respond_to?(:request)

      warden = controller.request.env["warden"]
      return unless warden.respond_to?(:user)

      warden.user
    end

    def recording_studio_actor
      return unless defined?(RecordingStudio)

      reader = RecordingStudio.configuration.actor
      reader.call if reader.respond_to?(:call)
    end
    private :warden_user, :recording_studio_actor

    def merge!(hash)
      return unless hash.respond_to?(:each)

      hash.each do |key, value|
        setter = "#{key}="
        public_send(setter, value) if respond_to?(setter)
      end
    end
  end
end
