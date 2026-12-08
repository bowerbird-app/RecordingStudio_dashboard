# frozen_string_literal: true

require "test_helper"

class DashboardLazyFrameTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = User.find_or_create_by!(email: "dashboard-lazy@example.com") do |user|
      user.password = "Password"
      user.password_confirmation = "Password"
    end
    sign_in @user
    @prepares = []
    Thread.current[:dashboard_prepares] = @prepares
  end

  teardown do
    Thread.current[:dashboard_prepares] = nil
  end

  test "initialize does not prepare widgets and the page skips deferred ones" do
    context = Demo::DashboardContext.for(:home, @user)
    component = RecordingStudioDashboard.component(:home, context: context, actor: @user)

    assert_empty @prepares

    lines = []
    previous = Rails.logger
    Rails.logger = capture_info(previous, lines)
    get root_path
    assert_response :success
    assert_includes @prepares, "Demo::OverviewComponent"
    assert_includes @prepares, "Demo::ChecklistComponent"
    refute_includes @prepares, "Demo::RecentItemsComponent"
    refute_includes @prepares, "Demo::MetricComponent"
    assert lines.any? { |line| line.include?("prepare overview") }
    refute lines.any? { |line| line.include?("prepare recent_items") }
    refute lines.any? { |line| line.include?("prepare downloads") }
    assert_select "turbo-frame[loading=lazy][src*='/recording_studio_dashboard/dashboards/home/widgets/recent_items']"
    assert_select "[data-dashboard-placement=recent_items] [role=status]"
  ensure
    Rails.logger = previous
  end

  test "the frame prepares and renders only the requested widget" do
    get recording_studio_dashboard.widget_path("home", "recent_items")

    assert_response :success
    assert_equal ["Demo::RecentItemsComponent"], @prepares
    assert_select "turbo-frame#recording_studio_dashboard_home_recent_items"
    assert_includes response.body, "Spring release"
    refute_includes response.body, "Getting started"
    refute_includes response.body, "Downloads"
    refute_includes response.body, "<html"
  end

  test "a cache hit does not prepare the widget again and another viewer does" do
    previous_store = ActionController::Base.cache_store
    ActionController::Base.cache_store = ActiveSupport::Cache::MemoryStore.new
    ActionController::Base.perform_caching = true

    get recording_studio_dashboard.widget_path("home", "recent_items")
    assert_response :success
    assert_equal ["Demo::RecentItemsComponent"], @prepares

    get recording_studio_dashboard.widget_path("home", "recent_items")
    assert_response :success
    assert_includes response.body, "Spring release"
    assert_equal ["Demo::RecentItemsComponent"], @prepares

    other = User.find_or_create_by!(email: "dashboard-lazy-other@example.com") do |user|
      user.password = "Password"
      user.password_confirmation = "Password"
    end
    sign_in other
    get recording_studio_dashboard.widget_path("home", "recent_items")
    assert_response :success
    assert_equal ["Demo::RecentItemsComponent", "Demo::RecentItemsComponent"], @prepares
  ensure
    ActionController::Base.cache_store = previous_store
  end

  test "the frame endpoint enforces permission and a signed-out request" do
    previous = RecordingStudioDashboard.configuration.context_builder
    RecordingStudioDashboard.configuration.context_builder = lambda do |actor:, **|
      Demo::DashboardContext.new(
        actor: actor,
        onboarding_incomplete: true,
        show_activity: true,
        permit_metrics: false,
        fail_if_loaded: true
      )
    end

    get recording_studio_dashboard.widget_path("home", "downloads")
    assert_response :forbidden
    assert_empty @prepares
    refute_includes response.body, "loaded without permission"

    get recording_studio_dashboard.widget_path("home", "missing")
    assert_response :not_found
    assert_empty @prepares

    sign_out @user
    get recording_studio_dashboard.widget_path("home", "recent_items")
    assert_response :unauthorized
    assert_empty @prepares
  ensure
    RecordingStudioDashboard.configuration.context_builder = previous
  end

  test "a saved board frame prepares only that placement" do
    load Rails.root.join("db/seeds.rb").to_s
    board = StudioBoard.find_by!(name: "My board")

    get recording_studio_dashboard.widget_path(board.id, "saved_items")

    assert_response :success
    assert_equal ["Demo::RecentItemsComponent"], @prepares
    assert_select "[data-collection-item]", count: 2
    refute_includes response.body, "Saves"
  end

  private

  def capture_info(logger, lines)
    wrapper = SimpleDelegator.new(logger)
    wrapper.define_singleton_method(:info) do |message = nil, &block|
      lines << message.to_s
      __getobj__.info(message, &block)
    end
    wrapper
  end
end
