# frozen_string_literal: true

require "test_helper"

class WidgetFragmentTest < Minitest::Test
  class Versioned
    def self.cache_key(_context, config)
      "metric-#{config[:value]}"
    end
  end

  class Silent
    def self.cache_key(_context, _config)
      nil
    end
  end

  class ShortLived
    def self.cache_expires_in(_context, _config)
      30.minutes
    end
  end

  class UnsetExpiry
    def self.cache_expires_in(_context, _config)
      nil
    end
  end

  class Plain
    def self.name
      "Plain"
    end
  end

  def test_key_includes_the_widget_version_actor_and_root
    key = RecordingStudioDashboard::WidgetFragment.key(
      widget: widget(Versioned, value: 4),
      context: context_for(9),
      actor: actor_for(3)
    )

    assert_equal(
      ["recording_studio_dashboard/widget", :metric, :downloads, "metric-4",
       "WidgetFragmentTest::Actor/3", "WidgetFragmentTest::Root/9"],
      key
    )
  end

  def test_a_different_actor_or_root_is_a_different_key
    first = RecordingStudioDashboard::WidgetFragment.key(
      widget: widget(Versioned, value: 4),
      context: context_for(1),
      actor: actor_for(1)
    )
    second = RecordingStudioDashboard::WidgetFragment.key(
      widget: widget(Versioned, value: 4),
      context: context_for(2),
      actor: actor_for(1)
    )
    third = RecordingStudioDashboard::WidgetFragment.key(
      widget: widget(Versioned, value: 4),
      context: context_for(1),
      actor: actor_for(2)
    )

    refute_equal first, second
    refute_equal first, third
  end

  def test_a_cached_fragment_is_written_with_the_twelve_hour_default
    writes = []
    controller = fragment_controller(writes)
    widget = widget(Versioned, value: 4)

    RecordingStudioDashboard::WidgetFragment.write(
      controller,
      ["recording_studio_dashboard/widget"],
      "<p>4</p>",
      expires_in: RecordingStudioDashboard::WidgetFragment.expires_in(widget: widget, context: context_for(1))
    )

    assert_equal(
      [[["recording_studio_dashboard/widget"], "<p>4</p>", { expires_in: 12.hours }]],
      writes
    )
  end

  def test_a_widget_cache_expires_in_overrides_the_default
    previous = RecordingStudioDashboard.configuration.widget_cache_expires_in
    RecordingStudioDashboard.configuration.widget_cache_expires_in = 2.hours
    context = context_for(1)

    assert_equal 12.hours, RecordingStudioDashboard::Configuration::DEFAULT_WIDGET_CACHE_EXPIRES_IN
    assert_equal(
      30.minutes,
      RecordingStudioDashboard::WidgetFragment.expires_in(widget: widget(ShortLived, value: 1), context: context)
    )
    assert_equal(
      2.hours,
      RecordingStudioDashboard::WidgetFragment.expires_in(widget: widget(Versioned, value: 1), context: context)
    )
  ensure
    RecordingStudioDashboard.configuration.widget_cache_expires_in = previous
  end

  def test_a_blank_expiry_stays_bounded_at_twelve_hours
    previous = RecordingStudioDashboard.configuration.widget_cache_expires_in
    RecordingStudioDashboard.configuration.widget_cache_expires_in = nil
    context = context_for(1)

    assert_equal(
      12.hours,
      RecordingStudioDashboard::WidgetFragment.expires_in(widget: widget(Versioned, value: 1), context: context)
    )
    assert_equal(
      12.hours,
      RecordingStudioDashboard::WidgetFragment.expires_in(widget: widget(UnsetExpiry, value: 1), context: context)
    )
  ensure
    RecordingStudioDashboard.configuration.widget_cache_expires_in = previous
  end

  def test_missing_or_blank_cache_key_does_not_cache
    context = Struct.new(:root_recording).new(nil)
    actor = nil

    assert_nil RecordingStudioDashboard::WidgetFragment.key(widget: widget(Plain, value: 1), context: context,
                                                            actor: actor)
    assert_nil RecordingStudioDashboard::WidgetFragment.key(widget: widget(Silent, value: 1), context: context,
                                                            actor: actor)
  end

  private

  def widget(component, value:)
    Struct.new(:widget, :id, :component, :config).new(:metric, :downloads, component, { value: value })
  end

  def fragment_controller(writes)
    Object.new.tap do |controller|
      controller.define_singleton_method(:write_fragment) do |key, markup, options = nil|
        writes << [key, markup, options]
        markup
      end
    end
  end

  class Actor
    attr_reader :id

    def initialize(id)
      @id = id
    end
  end

  class Root
    attr_reader :id

    def initialize(id)
      @id = id
    end
  end

  def actor_for(id)
    Actor.new(id)
  end

  def context_for(id)
    Struct.new(:root_recording).new(Root.new(id))
  end
end
