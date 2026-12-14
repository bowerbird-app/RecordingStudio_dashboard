# frozen_string_literal: true

require "test_helper"
require "action_controller"

class ConfigurationTest < Minitest::Test
  def setup
    @configuration = RecordingStudioDashboard::Configuration.new
  end

  def test_merge_ignores_unknown_keys
    @configuration.merge!(unknown_key: "ignored")

    refute_respond_to @configuration, :unknown_key
    assert_instance_of RecordingStudio::Hooks, @configuration.hooks
  end

  def test_merge_with_non_enumerable_is_noop
    original = @configuration.to_h

    @configuration.merge!(nil)

    assert_equal original[:hooks_registered], @configuration.to_h[:hooks_registered]
  end

  def test_initialize_uses_recording_studio_hooks
    assert_instance_of RecordingStudio::Hooks, @configuration.hooks
    refute_respond_to @configuration, :api_key
  end

  def test_merge_accepts_string_keys_for_unknown_values
    @configuration.merge!("unknown_key" => "string-key")

    refute_respond_to @configuration, :unknown_key
  end

  def test_to_h_reports_registered_hook_counts
    @configuration.hooks.before_initialize { nil }
    @configuration.hooks.before_initialize { nil }
    @configuration.hooks.after_service { nil }

    result = @configuration.to_h

    assert_equal 2, result.fetch(:hooks_registered).fetch(:before_initialize)
    assert_equal 1, result.fetch(:hooks_registered).fetch(:after_service)
  end

  def test_layout_defaults_to_nil_and_is_validated_by_layout_accept
    assert_nil @configuration.layout

    @configuration.layout = RecordingStudio::DEFAULT_LAYOUT
    assert_equal RecordingStudio::DEFAULT_LAYOUT, @configuration.layout

    @configuration.layout = false
    assert_equal false, @configuration.layout

    @configuration.layout = nil
    assert_nil @configuration.layout

    callable = ->(controller:) { controller && RecordingStudio::DEFAULT_LAYOUT }
    @configuration.layout = callable
    assert_equal callable, @configuration.layout

    error = assert_raises(ArgumentError) { @configuration.layout = 1 }
    assert_match(/layout must be/, error.message)

    error = assert_raises(ArgumentError) { @configuration.layout = ->(controller) { controller } }
    assert_match(/controller:/, error.message)

    @configuration.merge!(layout: RecordingStudio::DEFAULT_LAYOUT)
    assert_equal RecordingStudio::DEFAULT_LAYOUT, @configuration.layout
  end

  def test_configure_without_block_is_safe
    RecordingStudioDashboard.configure

    assert_kind_of RecordingStudioDashboard::Configuration, RecordingStudioDashboard.configuration
  end

  def test_parent_controller_defaults_to_the_host_application_controller
    assert_equal "::ApplicationController", @configuration.parent_controller
  end

  def test_parent_controller_must_be_a_class_name
    error = assert_raises(ArgumentError) { @configuration.parent_controller = ActionController::Base }
    assert_match(/class name/, error.message)

    error = assert_raises(ArgumentError) { @configuration.parent_controller = " " }
    assert_match(/class name/, error.message)
  end

  def test_parent_class_constantizes_the_configured_controller
    parent = Class.new(ActionController::Base)
    Object.const_set(:DashboardParentProbe, parent)
    @configuration.parent_controller = "::DashboardParentProbe"

    assert_equal parent, @configuration.parent_class
  ensure
    Object.send(:remove_const, :DashboardParentProbe) if Object.const_defined?(:DashboardParentProbe, false)
  end

  def test_parent_class_rejects_a_missing_or_non_controller_name
    @configuration.parent_controller = "::DashboardParentMissing"

    error = assert_raises(ArgumentError) { @configuration.parent_class }
    assert_match(/Could not find/, error.message)

    Object.const_set(:DashboardParentProbe, Class.new)
    @configuration.parent_controller = "::DashboardParentProbe"

    error = assert_raises(ArgumentError) { @configuration.parent_class }
    assert_match(/Action Controller/, error.message)
  ensure
    Object.send(:remove_const, :DashboardParentProbe) if Object.const_defined?(:DashboardParentProbe, false)
  end

  def test_widget_cache_expires_in_defaults_to_twelve_hours
    assert_equal 12.hours, @configuration.widget_cache_expires_in
    assert_equal 12.hours, RecordingStudioDashboard::Configuration::DEFAULT_WIDGET_CACHE_EXPIRES_IN

    @configuration.widget_cache_expires_in = 2.hours
    assert_equal 2.hours, @configuration.widget_cache_expires_in

    @configuration.merge!(widget_cache_expires_in: 3.hours)
    assert_equal 3.hours, @configuration.widget_cache_expires_in
  end

  def test_merge_assigns_parent_controller
    @configuration.merge!(parent_controller: "::ApplicationController")

    assert_equal "::ApplicationController", @configuration.parent_controller
  end
end
