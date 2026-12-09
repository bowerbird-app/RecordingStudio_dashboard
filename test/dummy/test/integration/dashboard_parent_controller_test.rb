# frozen_string_literal: true

require "test_helper"

class DashboardFrameParentController < ActionController::Base
  before_action :note_dashboard_frame_parent

  private

  def note_dashboard_frame_parent
    Thread.current[:dashboard_frame_parent] = true
  end
end

class DashboardParentControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  CONTROLLER_FILES = %w[
    application_controller.rb
    home_controller.rb
    widgets_controller.rb
  ].freeze

  setup do
    @previous_parent = RecordingStudioDashboard.configuration.parent_controller
    @user = User.find_or_create_by!(email: "dashboard-parent@example.com") do |user|
      user.password = "Password"
      user.password_confirmation = "Password"
    end
    sign_in @user
  end

  teardown do
    Thread.current[:dashboard_frame_parent] = nil
    RecordingStudioDashboard.configuration.parent_controller = @previous_parent if @previous_parent
    reload_dashboard_controllers!
  end

  test "engine controllers inherit the host application controller" do
    assert_equal "::ApplicationController", RecordingStudioDashboard.configuration.parent_controller
    assert_equal ::ApplicationController, RecordingStudioDashboard::ApplicationController.superclass
    assert_includes RecordingStudioDashboard::WidgetsController.ancestors, ::ApplicationController
    assert RecordingStudioDashboard::WidgetsController.private_instance_methods.include?(:require_actor)
  end

  test "a custom parent controller is honoured on the frame" do
    RecordingStudioDashboard.configuration.parent_controller = "::DashboardFrameParentController"
    reload_dashboard_controllers!

    assert_equal DashboardFrameParentController, RecordingStudioDashboard::ApplicationController.superclass

    get recording_studio_dashboard.widget_path("home", "recent_items")

    assert_response :success
    assert Thread.current[:dashboard_frame_parent]
    assert_includes response.body, "Spring release"
    refute_includes response.body, "<html"
    refute_includes response.body, "data-recording-studio-default-layout"

    Thread.current[:dashboard_frame_parent] = nil
    sign_out @user
    get recording_studio_dashboard.widget_path("home", "recent_items")

    assert_response :unauthorized
    assert_nil Thread.current[:dashboard_frame_parent]
    assert_empty response.body
  end

  private

  def reload_dashboard_controllers!
    %i[WidgetsController HomeController ApplicationController].each do |name|
      next unless RecordingStudioDashboard.const_defined?(name, false)

      RecordingStudioDashboard.send(:remove_const, name)
    end

    directory = RecordingStudioDashboard::Engine.root.join("app/controllers/recording_studio_dashboard")
    CONTROLLER_FILES.each { |file| load directory.join(file).to_s }
  end
end
