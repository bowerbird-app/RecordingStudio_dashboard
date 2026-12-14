# frozen_string_literal: true

module RecordingStudioDashboard
  class Configuration
    # Signed file URLs in cached widget HTML expire inside a day. Fragments
    # stay shorter than that unless a widget returns its own duration.
    DEFAULT_WIDGET_CACHE_EXPIRES_IN = 12.hours

    attr_reader :hooks, :layout, :parent_controller
    attr_accessor :context_builder, :definition_finder, :actor, :widget_cache_expires_in

    def initialize
      @hooks = RecordingStudio::Hooks.new
      @layout = nil
      @context_builder = nil
      @definition_finder = nil
      @actor = nil
      @parent_controller = "::ApplicationController"
      @widget_cache_expires_in = DEFAULT_WIDGET_CACHE_EXPIRES_IN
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

    # A String class name, read when the engine controllers load.
    # "::ApplicationController" is the host controller. Set this in an
    # initializer, before those controllers load, the way Devise does.
    def parent_controller=(name)
      unless name.is_a?(String) && name.present?
        raise ArgumentError, "parent_controller must be the host controller's class name"
      end

      @parent_controller = name
    end

    def parent_class
      controller = parent_controller.constantize
      return controller if controller.is_a?(Class) && controller <= ActionController::Metal

      raise ArgumentError, "#{parent_controller} must be an Action Controller class"
    rescue NameError
      raise ArgumentError, "Could not find parent controller #{parent_controller}"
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
