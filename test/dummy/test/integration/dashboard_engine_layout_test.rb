# frozen_string_literal: true

require "test_helper"

class DashboardEngineLayoutTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @previous_layout = RecordingStudioDashboard.configuration.layout
    @user = User.find_or_create_by!(email: "dashboard-layout@example.com") do |user|
      user.password = "Password"
      user.password_confirmation = "Password"
    end
    sign_in @user
  end

  teardown do
    RecordingStudioDashboard.configuration.layout = @previous_layout
  end

  test "nil layout falls through to the Recording Studio default" do
    RecordingStudioDashboard.configuration.layout = nil

    get "/recording_studio_dashboard"

    assert_response :ok
    assert_equal RecordingStudio::DEFAULT_LAYOUT, @controller.recording_studio_resolved_layout
  end

  test "a named layout is used" do
    RecordingStudioDashboard.configuration.layout = "application"

    get "/recording_studio_dashboard"

    assert_response :ok
    assert_equal "application", @controller.recording_studio_resolved_layout
  end

  test "false skips a layout" do
    RecordingStudioDashboard.configuration.layout = false

    get "/recording_studio_dashboard"

    assert_response :ok
    assert_equal false, @controller.recording_studio_resolved_layout
  end

  test "a signed-out visit to the engine root follows the host sign-in filter" do
    sign_out @user

    get "/recording_studio_dashboard"

    assert_redirected_to new_user_session_path
  end
end
