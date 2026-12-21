# frozen_string_literal: true

require "flat_pack"

module RecordingStudioDashboard
  module CachesWidgetBody
    def cached_body
      key = WidgetFragment.key(widget: @widget, context: @context, actor: @actor)
      cached = WidgetFragment.read(fragment_controller, key)
      return cached.html_safe if cache_hit?(cached)

      markup = body
      store_fragment(key, markup)
      markup
    end

    def store_fragment(key, markup)
      return if @widget.preparation&.state == :error
      return if removes_hidden_cell?

      WidgetFragment.write(
        fragment_controller,
        key,
        markup.to_s,
        expires_in: WidgetFragment.expires_in(widget: @widget, context: @context)
      )
    end

    def cache_hit?(cached)
      return false if cached.nil?
      return false if cached.blank? && hides_empty_inline?

      true
    end

    def hides_empty_inline?
      @inline && @widget.empty_state.policy == :hide
    end

    def removes_hidden_cell?
      hides_empty_inline? && @widget.preparation&.state == :empty
    end

    def hidden_empty
      return unless @inline

      raise ArgumentError, "lazy widget #{@widget.id} needs the dashboard id to leave its column" if @dashboard_id.nil?

      tag.turbo_stream(action: "remove", target: cell_dom_id)
    end

    def cell_dom_id
      self.class.cell_dom_id(@dashboard_id, @widget.id)
    end

    def fragment_controller
      return unless helpers.respond_to?(:controller)

      helpers.controller
    end

    def ensure_preparation
      return if @widget.preparation

      type = RecordingStudioDashboard.registry.widget(@widget.widget)
      preparation = Composer.prepare_widget(type: type, placement: @widget, context: @context)
      @widget = @widget.with(preparation: preparation)
    end
  end

  module RendersWidgetPlaceholder
    private

    def placeholder
      tag.turbo_frame(id: frame_dom_id, src: frame_src, loading: "lazy") do
        render(placeholder_component)
      end
    end

    def placeholder_component
      custom = @widget.component.placeholder(@context, @widget.config) if @widget.component.respond_to?(:placeholder)
      custom.nil? ? FlatPack::Skeleton::Component.new(variant: :rectangle) : custom
    end
  end

  class WidgetFrameComponent < ViewComponent::Base
    include CachesWidgetBody
    include RendersWidgetPlaceholder

    # Integer placements map onto Flatpack Grid cols: 12. A hash placement is
    # returned unchanged. Spans 4-6 are full width at base (2 of 2 tracks).
    # Tailwind scans GRID_UTILITIES. Flatpack emits those names at runtime.
    GRID_UTILITIES = %w[
      grid-cols-2 md:grid-cols-4 lg:grid-cols-12
      col-span-1 col-span-2 col-span-3 col-span-4 col-span-5 col-span-6
      col-span-7 col-span-8 col-span-9 col-span-10 col-span-11 col-span-12 col-span-full
      md:col-span-1 md:col-span-2 md:col-span-3 md:col-span-4 md:col-span-5 md:col-span-6
      md:col-span-7 md:col-span-8 md:col-span-9 md:col-span-10 md:col-span-11 md:col-span-12
      lg:col-span-1 lg:col-span-2 lg:col-span-3 lg:col-span-4 lg:col-span-5 lg:col-span-6
      lg:col-span-7 lg:col-span-8 lg:col-span-9 lg:col-span-10 lg:col-span-11 lg:col-span-12
    ].freeze
    ITEM_SPANS = {
      1 => { base: 1, md: 1, lg: 1 },
      2 => { base: 1, md: 1, lg: 2 },
      3 => { base: 1, md: 1, lg: 3 },
      4 => { base: 2, md: 2, lg: 4 },
      5 => { base: 2, md: 2, lg: 5 },
      6 => { base: 2, md: 2, lg: 6 },
      7 => { base: 2, md: 3, lg: 7 },
      8 => { base: 2, md: 3, lg: 8 },
      9 => { base: 2, md: 3, lg: 9 },
      10 => { base: 2, md: 4, lg: 10 },
      11 => { base: 2, md: 4, lg: 11 },
      12 => { base: 2, md: 4, lg: 12 }
    }.freeze

    def self.item_span(span)
      return span if span.is_a?(Hash)

      ITEM_SPANS.fetch(span)
    end

    def self.dom_id(dashboard_id, placement_id)
      "recording_studio_dashboard_#{dashboard_id}_#{placement_id}"
    end

    def self.cell_dom_id(dashboard_id, placement_id)
      "recording_studio_dashboard_cell_#{dashboard_id}_#{placement_id}"
    end

    def initialize(widget:, context:, actor: nil, dashboard_id: nil, inline: false)
      super()
      @widget = widget
      @context = context
      @actor = actor
      @dashboard_id = dashboard_id
      @inline = inline
    end

    def call
      return placeholder if @widget.loading == :lazy && !@inline

      markup = cached_body
      return markup unless @inline

      tag.turbo_frame(id: frame_dom_id) { markup }
    end

    def frame_data
      { dashboard_placement: @widget.id, dashboard_widget: @widget.widget,
        dashboard_span: SpanMath.layout_width(@widget.span),
        dashboard_state: @widget.preparation&.state || :deferred,
        dashboard_loading: @widget.loading || :eager }
    end

    private

    def frame_src
      raise ArgumentError, "lazy widget #{@widget.id} needs the dashboard id for its frame" if @dashboard_id.nil?

      helpers.recording_studio_dashboard.widget_path(@dashboard_id, @widget.id)
    end

    def frame_dom_id
      self.class.dom_id(@dashboard_id, @widget.id)
    end

    def body
      ensure_preparation
      case @widget.preparation.state
      when :content then render_widget
      when :empty then empty_body
      when :loading then render(placeholder_component)
      when :error then render(FlatPack::Alert::Component.new(title: copy(Translation::WIDGETS_ERROR),
                                                             style: :danger))
      end
    end

    def render_widget
      render(@widget.component.new(context: @context, config: @widget.config, preparation: @widget.preparation))
    end

    def empty_body
      case @widget.empty_state.policy
      when :hide then hidden_empty
      when :message then render(FlatPack::EmptyState::Component.new(title: empty_message, size: :sm))
      when :placeholder then render(placeholder_component)
      when :custom then render(@widget.empty_state.component.new(context: @context, config: @widget.config,
                                                                 preparation: @widget.preparation))
      end
    end

    def empty_message
      copy(@widget.preparation.message) ||
        copy(@widget.empty_state.message) ||
        copy(Translation::WIDGETS_EMPTY)
    end

    def copy(key)
      Translation.text(key)
    end
  end
end
