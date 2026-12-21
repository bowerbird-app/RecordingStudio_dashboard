# frozen_string_literal: true

require "test_helper"

class WidgetFramePlaceholderTest < ViewComponent::TestCase
  setup do
    CustomPlaceholder.seen_context = nil
    CustomPlaceholder.seen_config = nil
    NilPlaceholder.seen_context = nil
    NilPlaceholder.seen_config = nil
  end

  test "a widget without placeholder falls back to the default rectangle skeleton" do
    html = render_lazy(PlainWidget, config: { limit: 3 })

    assert_includes html, "turbo-frame"
    assert_includes html, "loading=\"lazy\""
    assert_includes html, "role=\"status\""
    refute_includes html, "Custom widget placeholder"
  end

  test "a custom placeholder renders in the lazy frame with context and config" do
    context = Context.new("studio")
    html = render_lazy(CustomPlaceholder, context: context, config: { limit: 4 })

    assert_includes html, "turbo-frame"
    assert_includes html, "Custom widget placeholder"
    refute_includes html, "role=\"status\""
    assert_equal context, CustomPlaceholder.seen_context
    assert_equal({ limit: 4 }, CustomPlaceholder.seen_config)
  end

  test "a custom placeholder renders for a loading preparation with context and config" do
    context = Context.new("studio")
    html = render_prepared(
      CustomPlaceholder,
      context: context,
      config: { limit: 5 },
      preparation: RecordingStudioDashboard::Preparation.loading
    )

    assert_includes html, "Custom widget placeholder"
    refute_includes html, "role=\"status\""
    assert_equal context, CustomPlaceholder.seen_context
    assert_equal({ limit: 5 }, CustomPlaceholder.seen_config)
  end

  test "a custom placeholder renders for empty policy placeholder with context and config" do
    context = Context.new("studio")
    html = render_prepared(
      CustomPlaceholder,
      context: context,
      config: { limit: 6 },
      preparation: RecordingStudioDashboard::Preparation.empty,
      empty: :placeholder
    )

    assert_includes html, "Custom widget placeholder"
    refute_includes html, "role=\"status\""
    assert_equal context, CustomPlaceholder.seen_context
    assert_equal({ limit: 6 }, CustomPlaceholder.seen_config)
  end

  test "a nil placeholder return falls back to the default rectangle skeleton" do
    context = Context.new("studio")

    lazy = render_lazy(NilPlaceholder, context: context, config: { limit: 7 })
    loading = render_prepared(
      NilPlaceholder,
      context: context,
      config: { limit: 8 },
      preparation: RecordingStudioDashboard::Preparation.loading
    )
    empty = render_prepared(
      NilPlaceholder,
      context: context,
      config: { limit: 9 },
      preparation: RecordingStudioDashboard::Preparation.empty,
      empty: :placeholder
    )

    [lazy, loading, empty].each do |html|
      assert_includes html, "role=\"status\""
      refute_includes html, "Custom widget placeholder"
    end
    assert_equal context, NilPlaceholder.seen_context
    assert_equal({ limit: 9 }, NilPlaceholder.seen_config)
  end

  private

  Context = Struct.new(:name)

  class PlainWidget < ViewComponent::Base
    def initialize(context:, config:, preparation:)
      super()
    end

    def call
      tag.p("Plain widget")
    end
  end

  class CustomPlaceholder < ViewComponent::Base
    class << self
      attr_accessor :seen_context, :seen_config
    end

    def self.placeholder(context, config)
      self.seen_context = context
      self.seen_config = config
      new
    end

    def call
      tag.p("Custom widget placeholder")
    end
  end

  class NilPlaceholder < ViewComponent::Base
    class << self
      attr_accessor :seen_context, :seen_config
    end

    def self.placeholder(context, config)
      self.seen_context = context
      self.seen_config = config
      nil
    end

    def call
      tag.p("Nil placeholder widget")
    end
  end

  def render_lazy(component, context: Context.new("studio"), config: {})
    render_frame(
      component: component,
      context: context,
      config: config,
      preparation: nil,
      loading: :lazy,
      inline: false,
      empty: :hide
    )
  end

  def render_prepared(component, context:, config:, preparation:, empty: :hide)
    render_frame(
      component: component,
      context: context,
      config: config,
      preparation: preparation,
      loading: :eager,
      inline: true,
      empty: empty
    )
  end

  def render_frame(component:, context:, config:, preparation:, loading:, inline:, empty:)
    widget = RecordingStudioDashboard::LaidWidget.new(
      id: :quiet,
      widget: :note,
      span: 6,
      component: component,
      config: config,
      preparation: preparation,
      empty_state: RecordingStudioDashboard::EmptyState.coerce(empty, message: nil, component: nil),
      loading: loading
    )
    render_inline(
      RecordingStudioDashboard::WidgetFrameComponent.new(
        widget: widget, context: context, dashboard_id: :home, inline: inline
      )
    )
    rendered_content
  end
end
