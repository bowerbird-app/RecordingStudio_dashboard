# frozen_string_literal: true

require "test_helper"

class WidgetFrameEmptyTest < ViewComponent::TestCase
  test "an inline hide frame removes the cell and the other policies keep a body" do
    hide = render_frame(:hide, inline: true)
    message = render_frame(:message, inline: true)
    placeholder = render_frame(:placeholder, inline: true)
    custom = render_frame(:custom, inline: true, component: CustomEmpty)
    page = render_frame(:hide, inline: false)

    cell_id = RecordingStudioDashboard::WidgetFrameComponent.cell_dom_id("columns", "quiet")
    assert_includes hide, %(<turbo-stream action="remove" target="#{cell_id}"></turbo-stream>)
    refute_includes hide, "Nothing to show yet"
    assert_includes message, "Nothing to show yet"
    refute_includes message, "turbo-stream"
    assert_includes placeholder, "role=\"status\""
    refute_includes placeholder, "turbo-stream"
    assert_includes custom, "Bring your own empty"
    refute_includes custom, "turbo-stream"
    assert_predicate page, :blank?
  end

  test "an inline hide frame without a dashboard id raises" do
    error = assert_raises(ArgumentError) { render_frame(:hide, inline: true, dashboard_id: nil) }

    assert_includes error.message, "needs the dashboard id"
  end

  private

  def render_frame(policy, inline:, component: nil, dashboard_id: :columns)
    widget = RecordingStudioDashboard::LaidWidget.new(
      id: :quiet,
      widget: :note,
      span: 6,
      component: CustomEmpty,
      config: {},
      preparation: RecordingStudioDashboard::Preparation.empty,
      empty_state: RecordingStudioDashboard::EmptyState.coerce(policy, message: nil, component: component),
      loading: :eager
    )
    render_inline(
      RecordingStudioDashboard::WidgetFrameComponent.new(
        widget: widget, context: Object.new, dashboard_id: dashboard_id, inline: inline
      )
    )
    rendered_content
  end

  class CustomEmpty < ViewComponent::Base
    def initialize(context:, config:, preparation:)
      super()
    end

    def call
      tag.p("Bring your own empty")
    end
  end
end
