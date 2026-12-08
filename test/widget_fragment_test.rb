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
