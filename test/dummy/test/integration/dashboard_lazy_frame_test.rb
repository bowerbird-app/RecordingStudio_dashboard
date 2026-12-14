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

  test "a cached widget fragment expires after twelve hours" do
    with_fragment_cache do |store|
      get recording_studio_dashboard.widget_path("home", "recent_items")

      assert_response :success
      assert_equal ["Demo::RecentItemsComponent"], @prepares
      assert_equal [12.hours], store.fragment_expiries
      assert_includes response.body, "Spring release"

      travel 11.hours do
        get recording_studio_dashboard.widget_path("home", "recent_items")

        assert_response :success
        assert_equal ["Demo::RecentItemsComponent"], @prepares
        assert_includes response.body, "Spring release"
      end

      travel 12.hours + 1.minute do
        get recording_studio_dashboard.widget_path("home", "recent_items")

        assert_response :success
        assert_equal ["Demo::RecentItemsComponent", "Demo::RecentItemsComponent"], @prepares
        assert_includes response.body, "Spring release"
        assert_equal [12.hours, 12.hours], store.fragment_expiries
      end
    end
  end

  test "a widget cache_expires_in replaces the twelve hour fragment lifetime" do
    with_fragment_cache do |store|
      Demo::RecentItemsComponent.define_singleton_method(:cache_expires_in) { |_context, _config| 30.minutes }

      get recording_studio_dashboard.widget_path("home", "recent_items")

      assert_response :success
      assert_equal ["Demo::RecentItemsComponent"], @prepares
      assert_equal [30.minutes], store.fragment_expiries

      travel 29.minutes do
        get recording_studio_dashboard.widget_path("home", "recent_items")

        assert_response :success
        assert_equal ["Demo::RecentItemsComponent"], @prepares
        assert_includes response.body, "Spring release"
      end

      travel 30.minutes + 1.second do
        get recording_studio_dashboard.widget_path("home", "recent_items")

        assert_response :success
        assert_equal ["Demo::RecentItemsComponent", "Demo::RecentItemsComponent"], @prepares
        assert_includes response.body, "Spring release"
        assert_equal [30.minutes, 30.minutes], store.fragment_expiries
      end
    end
  ensure
    remove_recent_items_expiry
  end

  test "config widget_cache_expires_in replaces the twelve hour default" do
    previous = RecordingStudioDashboard.configuration.widget_cache_expires_in
    RecordingStudioDashboard.configuration.widget_cache_expires_in = 2.hours

    with_fragment_cache do |store|
      get recording_studio_dashboard.widget_path("home", "recent_items")

      assert_response :success
      assert_equal [2.hours], store.fragment_expiries
      assert_equal ["Demo::RecentItemsComponent"], @prepares
    end
  ensure
    RecordingStudioDashboard.configuration.widget_cache_expires_in = previous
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

  test "the frame stays a fragment when a layout is configured" do
    previous = RecordingStudioDashboard.configuration.layout
    RecordingStudioDashboard.configuration.layout = RecordingStudio::DEFAULT_LAYOUT

    get recording_studio_dashboard.widget_path("home", "recent_items")

    assert_response :success
    refute_includes response.body, "<html"
    refute_includes response.body, "data-recording-studio-default-layout"
    assert_select "turbo-frame#recording_studio_dashboard_home_recent_items"
  ensure
    RecordingStudioDashboard.configuration.layout = previous
  end

  test "host before_actions and helpers run before the frame context is built" do
    previous = RecordingStudioDashboard.configuration.context_builder
    install_host_probe
    seen = nil
    sentinel = User.find_or_create_by!(email: "dashboard-frame-sentinel@example.com") do |user|
      user.password = "Password"
      user.password_confirmation = "Password"
    end
    Thread.current[:dashboard_host_sentinel] = sentinel
    RecordingStudioDashboard.configuration.context_builder = lambda do |controller:, actor:, **|
      seen = {
        actor: actor,
        current_actor: Current.actor,
        root_actor: RecordingStudio::RootSwitchable::Current.actor,
        helper: controller.helpers.host_dashboard_frame,
        host_setup: Thread.current[:dashboard_host_setup]
      }
      Demo::DashboardContext.for(:home, actor)
    end

    get recording_studio_dashboard.widget_path("home", "recent_items")

    assert_response :success
    assert_equal @user, seen[:actor]
    assert_equal sentinel, seen[:current_actor]
    assert_equal @user, seen[:root_actor]
    assert_equal @user.id, seen[:host_setup]
    assert_equal @user.email, seen[:helper]
    refute_includes response.body, sentinel.email
  ensure
    RecordingStudioDashboard.configuration.context_builder = previous
    remove_host_probe
    Thread.current[:dashboard_host_sentinel] = nil
    Thread.current[:dashboard_host_setup] = nil
  end

  test "a frame sees only the signed-in user's root" do
    previous = RecordingStudioDashboard.configuration.context_builder
    owner = User.find_or_create_by!(email: "dashboard-frame-owner@example.com") do |user|
      user.password = "Password"
      user.password_confirmation = "Password"
    end
    other = User.find_or_create_by!(email: "dashboard-frame-other@example.com") do |user|
      user.password = "Password"
      user.password_confirmation = "Password"
    end
    owner_root = grant_owner!(owner, Workspace.create!(name: "Frame Owner Workspace #{SecureRandom.hex(4)}"))
    other_root = grant_owner!(other, Workspace.create!(name: "Frame Other Workspace #{SecureRandom.hex(4)}"))
    seen = {}
    RecordingStudioDashboard.configuration.context_builder = lambda do |controller:, actor:, **|
      seen[actor.email] = controller.current_root_recording&.id
      Demo::DashboardContext.for(:home, actor)
    end

    sign_in owner
    get recording_studio_dashboard.widget_path("home", "recent_items")
    assert_response :success
    refute_includes response.body, other.email

    sign_in other
    get recording_studio_dashboard.widget_path("home", "recent_items")
    assert_response :success
    refute_includes response.body, owner.email

    assert_equal owner_root.id, seen[owner.email]
    assert_equal other_root.id, seen[other.email]
    refute_equal seen[owner.email], seen[other.email]
  ensure
    RecordingStudioDashboard.configuration.context_builder = previous
    sign_in @user
  end

  test "a signed-out frame stays 401 before host setup" do
    previous = RecordingStudioDashboard.configuration.context_builder
    install_host_probe
    called = false
    RecordingStudioDashboard.configuration.context_builder = lambda do |**|
      called = true
      raise "context built without an actor"
    end

    sign_out @user
    get recording_studio_dashboard.widget_path("home", "recent_items")

    assert_response :unauthorized
    assert_empty response.body
    assert_empty @prepares
    refute called
    assert_nil Thread.current[:dashboard_host_setup]
  ensure
    RecordingStudioDashboard.configuration.context_builder = previous
    remove_host_probe
    Thread.current[:dashboard_host_setup] = nil
  end

  test "a deferred hide row keeps both cells until each frame loads" do
    get dashboard_path(:columns)

    assert_response :success
    assert_select "[data-dashboard-row=messages][data-controller='recording-studio-dashboard--row']"
    assert_select "[data-dashboard-row=quiet_week][data-controller='recording-studio-dashboard--row']"
    assert_select "#recording_studio_dashboard_cell_columns_quiet_messages[data-dashboard-cell=quiet_messages]"
    assert_select "#recording_studio_dashboard_cell_columns_kept_card[data-dashboard-cell=kept_card]"
    assert_select "#recording_studio_dashboard_cell_columns_quiet_left"
    assert_select "#recording_studio_dashboard_cell_columns_quiet_right"
    assert_select "turbo-stream", count: 0
    assert_includes response.body, "Messages"
    assert_includes response.body, "Quiet week"
    assert_includes response.body, "controllers/recording_studio_dashboard/row_controller"
  end

  test "a lazy hide empty frame removes its grid cell and stays html" do
    get recording_studio_dashboard.widget_path("columns", "quiet_messages")

    cell_id = RecordingStudioDashboard::WidgetFrameComponent.cell_dom_id("columns", "quiet_messages")
    frame_id = RecordingStudioDashboard::WidgetFrameComponent.dom_id("columns", "quiet_messages")

    assert_response :success
    assert_equal "text/html", response.media_type
    assert_equal ["Demo::RecentItemsComponent"], @prepares
    assert_select "turbo-frame##{frame_id} turbo-stream[action=remove][target=#{cell_id}]"
    refute_includes response.body, "Nothing to show yet"
    refute_includes response.body, "No recent items yet"
  end

  test "a lazy hide frame with content does not remove its cell" do
    get recording_studio_dashboard.widget_path("columns", "kept_card")

    assert_response :success
    assert_includes response.body, "is ready"
    assert_select "turbo-stream", count: 0
  end

  test "a lazy message empty frame keeps its body" do
    get recording_studio_dashboard.widget_path("empty", "empty_items")

    assert_response :success
    assert_includes response.body, "No recent items yet"
    assert_select "turbo-stream", count: 0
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

  class FragmentExpiryStore < ActiveSupport::Cache::MemoryStore
    attr_reader :fragment_expiries

    def initialize
      super
      @fragment_expiries = []
    end

    def write(name, value, options = nil)
      @fragment_expiries << options[:expires_in] if fragment_key?(name) && options.is_a?(Hash)
      super
    end

    def fragment_key?(name)
      Array(name).flatten.include?("recording_studio_dashboard/widget")
    end
  end

  def with_fragment_cache
    store = FragmentExpiryStore.new
    previous_store = ActionController::Base.cache_store
    previous_caching = ActionController::Base.perform_caching
    ActionController::Base.cache_store = store
    ActionController::Base.perform_caching = true
    yield store
  ensure
    ActionController::Base.cache_store = previous_store
    ActionController::Base.perform_caching = previous_caching
  end

  def remove_recent_items_expiry
    return unless Demo::RecentItemsComponent.respond_to?(:cache_expires_in)

    Demo::RecentItemsComponent.singleton_class.remove_method(:cache_expires_in)
  end

  def install_host_probe
    ApplicationController.class_eval do
      def note_dashboard_host_setup
        Thread.current[:dashboard_host_setup] = current_user&.id
        sentinel = Thread.current[:dashboard_host_sentinel]
        Current.actor = sentinel if sentinel
      end
    end
    ApplicationController.before_action :note_dashboard_host_setup
    @host_probe = true
  end

  def remove_host_probe
    return unless @host_probe

    ApplicationController.skip_before_action :note_dashboard_host_setup
    @host_probe = false
  end

  def grant_owner!(user, workspace)
    recording = RecordingStudio.create_root_recording!(workspace, actor: user)
    result = RecordingStudioAccessible.bootstrap_owner_access!(recording: recording, actor: user)
    raise result.error if result.failure?

    recording
  end

  def capture_info(logger, lines)
    wrapper = SimpleDelegator.new(logger)
    wrapper.define_singleton_method(:info) do |message = nil, &block|
      lines << message.to_s
      __getobj__.info(message, &block)
    end
    wrapper
  end
end
