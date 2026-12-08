# frozen_string_literal: true

require "test_helper"

class DashboardRenderTest < ViewComponent::TestCase
  setup do
    @actor = Struct.new(:email, :id).new("ada@example.com", 4)
    @context = Demo::DashboardContext.for(:home, @actor)
    @prepares = []
    Thread.current[:dashboard_prepares] = @prepares
  end

  teardown do
    Thread.current[:dashboard_prepares] = nil
  end

  test "building the component does not prepare widgets" do
    RecordingStudioDashboard::DashboardComponent.new(
      definition: RecordingStudioDashboard.registry.dashboard(:home),
      context: @context,
      actor: @actor
    )

    assert_empty @prepares
  end

  test "rendering prepares the first row and leaves later rows deferred" do
    render_inline(RecordingStudioDashboard.component(:home, context: @context, actor: @actor))
    html = rendered_content

    assert_includes @prepares, "Demo::OverviewComponent"
    assert_includes @prepares, "Demo::ChecklistComponent"
    refute_includes @prepares, "Demo::RecentItemsComponent"
    refute_includes @prepares, "Demo::MetricComponent"
    assert_includes html, "turbo-frame"
    assert_includes html, "loading=\"lazy\""
    assert_includes html, "widgets/recent_items"
    assert_includes html, "role=\"status\""
    refute_includes html, "Spring release"
  end
end
