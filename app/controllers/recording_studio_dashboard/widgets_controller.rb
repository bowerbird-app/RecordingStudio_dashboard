# frozen_string_literal: true

module RecordingStudioDashboard
  class WidgetsController < ApplicationController
    layout false

    # No actor is 401 before host filters. A parent sign-in redirect must not
    # replace the fragment. Filters run once an actor is resolved, and
    # context_builder then sees that controller.
    prepend_before_action :require_actor

    def show
      actor = RecordingStudioDashboard.configuration.resolve_actor(self)
      return head :unauthorized if actor.nil?

      render_frame(actor)
    end

    private

    def require_actor
      head :unauthorized if RecordingStudioDashboard.configuration.resolve_actor(self).nil?
    end

    def render_frame(actor)
      definition = RecordingStudioDashboard.lookup_definition(params[:dashboard_id])
      assign_actor(actor)
      context = RecordingStudioDashboard.configuration.build_context(definition, self, actor)
      render_admission(admit(definition, context, actor), definition, context, actor)
    end

    def admit(definition, context, actor)
      Composer.admit(
        definition: definition,
        context: context,
        overrides: RecordingStudioDashboard.preferences_for(definition, actor),
        placement_id: params[:id]
      )
    end

    def assign_actor(actor)
      return unless defined?(Current)
      return if Current.actor.present?

      Current.actor = actor
    end

    def render_admission(result, definition, context, actor)
      return head :not_found if result == :missing
      return head :forbidden if result == :forbidden

      render(frame_component(result, definition, context, actor), layout: false)
    end

    def frame_component(widget, definition, context, actor)
      WidgetFrameComponent.new(
        widget: widget, context: context, actor: actor, dashboard_id: definition.id, inline: true
      )
    end
  end
end
