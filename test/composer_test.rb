# frozen_string_literal: true

require "test_helper"

class ComposerTest < Minitest::Test
  class Probe
    def self.prepare(context, config)
      context.loaded << config[:name]
      raise "probe failed" if config[:boom]
      return RecordingStudioDashboard::Preparation.loading if config[:loading]
      return RecordingStudioDashboard::Preparation.empty if config[:value].nil?

      RecordingStudioDashboard::Preparation.content(config[:value], truncated: config.fetch(:truncated, false))
    end
  end

  class Context
    attr_reader :loaded

    def initialize(show_setup: true, allow_metrics: true)
      @show_setup = show_setup
      @allow_metrics = allow_metrics
      @loaded = []
    end

    def show_setup?
      @show_setup
    end

    def allow_metrics?
      @allow_metrics
    end
  end

  def setup
    RecordingStudioDashboard.reset!
    RecordingStudioDashboard.register_widget(
      :metric, component: Probe, default_span: 6, options: %i[name value loading boom truncated],
               permission: lambda(&:allow_metrics?)
    )
    RecordingStudioDashboard.register_widget(:setup, component: Probe, default_span: 6, options: %i[name value])
    @context = Context.new
  end

  def teardown
    RecordingStudioDashboard.reset!
  end

  def test_two_widget_types_share_a_row_and_keep_separate_config
    definition = register_home
    layout = compose(definition)

    row = layout.rows.first
    assert_equal %i[downloads setup], row.widgets.map(&:id)
    assert_equal [6, 6], row.widgets.map(&:span)
    assert_equal %w[downloads steps], @context.loaded
    assert_nil layout.rows[1].widgets.first.preparation
    assert_equal :lazy, layout.rows[1].widgets.first.loading
  end

  def test_a_collection_is_one_placement
    definition = RecordingStudioDashboard.register(:collection) do
      row :stats, title: "tests.stats" do
        widget :metric, id: :recent, span: 12, config: { name: "recent", value: [1, 2, 3] }
      end
    end
    widget = compose(definition).rows.first.widgets.first

    assert_equal :recent, widget.id
    assert_equal :metric, widget.widget
    assert_equal [1, 2, 3], widget.preparation.data
  end

  def test_hidden_widget_expands_the_remaining_widget
    @context = Context.new(show_setup: false)
    row = compose(register_home).rows.first

    assert_equal [:downloads], row.widgets.map(&:id)
    assert_equal 12, row.widgets.first.span
    refute_includes @context.loaded, "steps"
  end

  def test_hash_span_passes_through_when_the_row_is_full
    definition = RecordingStudioDashboard.register(:hashed) do
      row :studio do
        widget :metric, id: :downloads, span: { base: 2, lg: 6 }, config: { name: "downloads", value: 4 }
        widget :setup, id: :setup, span: { base: 2, lg: 6 }, config: { name: "steps", value: "steps" }
      end
    end

    assert_equal [{ base: 2, lg: 6 }, { base: 2, lg: 6 }], compose(definition).rows.first.widgets.map(&:span)
  end

  def test_invalid_span_hash_raises_at_definition
    error = assert_raises(ArgumentError) do
      RecordingStudioDashboard.register(:bad_span) do
        row :studio do
          widget :metric, span: { base: 2, xs: 1 }, config: { name: "downloads", value: 4 }
        end
      end
    end

    assert_match(/invalid span breakpoints: xs/, error.message)
  end

  def test_preserve_keeps_the_configured_span
    definition = RecordingStudioDashboard.register(:preserved) do
      row :studio, collapse: :preserve do
        widget :metric, id: :downloads, span: 6, config: { name: "downloads", value: 4 }
        widget :setup, id: :setup, span: 6, config: { name: "steps", value: "steps" }, visible_if: :show_setup?
      end
    end
    @context = Context.new(show_setup: false)
    widget = compose(definition).rows.first.widgets.first

    assert_equal 6, widget.span
  end

  def test_permission_skips_loading_and_removes_the_row_when_nothing_remains
    @context = Context.new(allow_metrics: false)
    layout = compose(register_home)

    assert_equal [:studio], layout.rows.map(&:id)
    assert_equal ["steps"], @context.loaded
  end

  def test_empty_hide_removes_the_widget_and_empty_message_keeps_it
    RecordingStudioDashboard.register_widget(:note, component: Probe, options: %i[name value], empty: :message,
                                                    empty_message: "tests.quiet")
    definition = RecordingStudioDashboard.register(:notes) do
      row :notes, title: "tests.notes" do
        widget :metric, id: :blank, span: 6, config: { name: "blank", value: nil }
        widget :note, id: :quiet, span: 6, config: { name: "quiet", value: nil }
      end
    end
    widgets = compose(definition).rows.first.widgets

    assert_equal [:quiet], widgets.map(&:id)
    assert_equal :empty, widgets.first.preparation.state
    assert_equal 12, widgets.first.span
  end

  def test_a_row_disappears_when_every_widget_is_hidden_unless_it_has_an_empty_state
    definition = RecordingStudioDashboard.register(:rows) do
      row :gone, title: "tests.gone" do
        widget :setup, visible_if: :show_setup?, config: { name: "steps", value: "steps" }
      end
      row :kept, title: "tests.kept", empty: { policy: :message, message: "tests.section_empty" } do
        widget :setup, id: :other, visible_if: :show_setup?, config: { name: "other", value: "other" }
      end
    end
    @context = Context.new(show_setup: false)
    layout = compose(definition)

    assert_equal [:kept], layout.rows.map(&:id)
    assert_empty layout.rows.first.widgets
    assert_equal :message, layout.rows.first.empty_state.policy
  end

  def test_one_widget_error_is_logged_and_does_not_drop_the_other_widget
    logger = Class.new do
      attr_reader :lines

      def initialize
        @lines = []
      end

      def error(message)
        @lines << message
      end
    end.new
    definition = RecordingStudioDashboard.register(:risky) do
      row :studio do
        widget :metric, id: :bad, config: { name: "bad", boom: true }
        widget :metric, id: :good, config: { name: "good", value: 1 }
      end
    end
    previous = Rails.logger
    Rails.logger = logger
    widgets = compose(definition).rows.first.widgets

    assert_equal %i[bad good], widgets.map(&:id)
    assert_equal :error, widgets.first.preparation.state
    assert_instance_of RuntimeError, widgets.first.preparation.error
    assert_equal :content, widgets.last.preparation.state
    assert_includes logger.lines.first, "probe failed"
  ensure
    Rails.logger = previous
  end

  def test_nil_is_not_treated_as_zero
    definition = RecordingStudioDashboard.register(:figures) do
      row :figures do
        widget :metric, id: :missing, config: { name: "missing", value: nil }
        widget :metric, id: :zero, config: { name: "zero", value: 0 }
      end
    end
    widgets = compose(definition).rows.first.widgets

    assert_equal [:zero], widgets.map(&:id)
    assert_equal 0, widgets.first.preparation.data
  end

  def test_fixed_policy_ignores_hide_overrides_and_personalised_policy_applies_them
    fixed = compose(register_home, RecordingStudioDashboard::Overrides.parse("hidden_placements" => ["setup"]))
    personal = RecordingStudioDashboard.register(:personal, policy: :personalised) do
      row :studio do
        widget :metric, id: :downloads, span: 6, mandatory: true, config: { name: "downloads", value: 4 }
        widget :setup, id: :setup, span: 6, config: { name: "steps", value: "steps" }
      end
    end
    hidden = compose(personal, RecordingStudioDashboard::Overrides.parse("hidden_placements" => %w[setup downloads]))

    assert_equal %i[downloads setup], fixed.rows.first.widgets.map(&:id)
    assert_equal [:downloads], hidden.rows.first.widgets.map(&:id)
    assert_equal 12, hidden.rows.first.widgets.first.span
  end

  def test_widget_type_can_be_placed_twice_with_isolated_config
    definition = RecordingStudioDashboard.register(:twice) do
      row :stats do
        widget :metric, id: :downloads, config: { name: "downloads", value: 4 }
        widget :metric, id: :views, config: { name: "views", value: 9 }
      end
    end
    widgets = compose(definition).rows.first.widgets

    assert_equal %i[downloads views], widgets.map(&:id)
    assert_equal %i[metric metric], widgets.map(&:widget)
    assert_equal([4, 9], widgets.map { |widget| widget.preparation.data })
  end

  def test_layout_hash_reuses_a_registered_widget_without_registering_a_new_dashboard
    definition = RecordingStudioDashboard.definition_from_layout(
      "board-1",
      { "rows" => [{ "id" => "saved", "title" => "tests.saved", "placements" => [
        { "id" => "saved_downloads", "widget" => "metric", "span" => 12,
          "config" => { "name" => "saved", "value" => 7 } }
      ] }] }
    )
    widget = compose(definition).rows.first.widgets.first

    assert_equal :saved_downloads, widget.id
    assert_equal 7, widget.preparation.data
    assert_raises(KeyError) { RecordingStudioDashboard.registry.dashboard("board-1") }
  end

  def test_widget_type_visible_if_skips_prepare
    RecordingStudioDashboard.reset!
    RecordingStudioDashboard.register_widget(
      :metric, component: Probe, default_span: 12, options: %i[name value], visible_if: :show_setup?
    )
    definition = RecordingStudioDashboard.register(:gated) do
      row :stats do
        widget :metric, id: :downloads, config: { name: "downloads", value: 4 }
      end
    end

    @context = Context.new(show_setup: false)
    assert_empty compose(definition).rows
    assert_empty @context.loaded

    @context = Context.new(show_setup: true)
    assert_equal [:downloads], compose(definition).rows.first.widgets.map(&:id)
    assert_equal ["downloads"], @context.loaded
  end

  def test_added_widget_uses_the_row_placement_order
    definition = RecordingStudioDashboard.register(:arranged, policy: :personalised) do
      row :stats do
        widget :metric, id: :downloads, span: 6, config: { name: "downloads", value: 4 }
        widget :metric, id: :views, span: 6, config: { name: "views", value: 9 }
      end
    end
    overrides = RecordingStudioDashboard::Overrides.parse(
      "placement_order" => { "stats" => %w[extra views downloads] },
      "added" => [{
        "id" => "extra", "widget" => "metric", "row" => "stats", "span" => 4,
        "config" => { "name" => "extra", "value" => 1 }
      }]
    )

    assert_equal %i[extra views downloads], compose(definition, overrides).rows.first.widgets.map(&:id)
  end

  def test_row_action_stays_when_a_widget_list_is_truncated
    definition = RecordingStudioDashboard.register(:truncated) do
      row :activity, title: "tests.activity", action: { label: "tests.view_all", url: "/all" } do
        widget :metric, id: :recent, config: { name: "recent", value: [1, 2], truncated: true }
      end
    end
    row = compose(definition).rows.first

    assert_equal "tests.view_all", row.action.label
    assert_equal "/all", row.action.url
  end

  def test_row_action_is_omitted_when_nothing_is_truncated
    definition = RecordingStudioDashboard.register(:short) do
      row :activity, title: "tests.activity", action: { label: "tests.view_all", url: "/all" } do
        widget :metric, id: :recent, config: { name: "recent", value: [1] }
      end
    end
    row = compose(definition).rows.first

    assert_nil row.action
    assert_equal "tests.activity", row.title
    assert_equal [1], row.widgets.first.preparation.data
  end

  def test_row_action_is_omitted_when_the_row_is_empty
    definition = RecordingStudioDashboard.register(:vacant) do
      row :activity, title: "tests.activity", action: { label: "tests.view_all", url: "/all" },
                     empty: { policy: :message, message: "tests.nothing_yet" } do
        widget :metric, id: :recent, config: { name: "recent", value: nil }
      end
    end
    row = compose(definition).rows.first

    assert_nil row.action
    assert_equal "tests.activity", row.title
    assert_empty row.widgets
  end

  def test_heading_buttons_stay_when_nothing_is_truncated
    definition = RecordingStudioDashboard.register(:buttons) do
      row :activity, title: "tests.activity",
                     action: { label: "tests.view_all", url: "/all" },
                     buttons: [{ label: "tests.new", url: "/new" }] do
        widget :metric, id: :recent, config: { name: "recent", value: [1] }
      end
    end
    row = compose(definition).rows.first

    assert_nil row.action
    assert_equal ["tests.new"], row.buttons.map(&:label)
    assert_equal ["/new"], row.buttons.map(&:url)
  end

  def test_heading_buttons_keep_declared_order_when_the_action_shows
    definition = RecordingStudioDashboard.register(:ordered) do
      row :activity, title: "tests.activity",
                     action: { label: "tests.view_all", url: "/all" },
                     buttons: [{ label: "tests.new", url: "/new" }, { label: "tests.edit", url: "/edit" }] do
        widget :metric, id: :recent, config: { name: "recent", value: [1, 2], truncated: true }
      end
    end
    row = compose(definition).rows.first

    assert_equal "tests.view_all", row.action.label
    assert_equal %w[tests.new tests.edit], row.buttons.map(&:label)
  end

  def test_heading_button_visible_if_hides_that_button_only
    @context = Context.new(show_setup: false)
    definition = RecordingStudioDashboard.register(:gated_buttons) do
      row :activity, title: "tests.activity",
                     buttons: [
                       { label: "tests.new", url: "/new" },
                       { label: "tests.archive", url: "/old", visible_if: :show_setup? }
                     ] do
        widget :metric, id: :recent, config: { name: "recent", value: [1] }
      end
    end
    row = compose(definition).rows.first

    assert_equal ["tests.new"], row.buttons.map(&:label)
  end

  def test_layout_hash_accepts_heading_buttons
    definition = RecordingStudioDashboard.definition_from_layout(
      "board-buttons",
      { "rows" => [{
        "id" => "saved",
        "title" => "tests.saved",
        "buttons" => [{
          "label" => "tests.new",
          "url" => "/new",
          "icon" => "plus",
          "method" => "post",
          "visible_if" => "show_setup?"
        }],
        "placements" => [{
          "id" => "saved_downloads", "widget" => "metric", "span" => 12,
          "config" => { "name" => "saved", "value" => 7 }
        }]
      }] }
    )
    button = compose(definition).rows.first.buttons.first

    assert_equal "tests.new", button.label
    assert_equal "/new", button.url
    assert_equal "plus", button.icon
    assert_equal :post, button.http_method
    assert_equal :show_setup?, button.visible_if
  end

  def test_layout_hash_hides_a_heading_button_whose_predicate_is_false
    @context = Context.new(show_setup: false)
    definition = RecordingStudioDashboard.definition_from_layout(
      "board-hidden-button",
      { "rows" => [{
        "id" => "saved",
        "buttons" => [{ "label" => "tests.archive", "url" => "/old", "visible_if" => "show_setup?" }],
        "placements" => [{
          "id" => "saved_downloads", "widget" => "metric", "span" => 12,
          "config" => { "name" => "saved", "value" => 7 }
        }]
      }] }
    )

    assert_empty compose(definition).rows.first.buttons
  end

  def test_heading_button_keeps_a_predicate_and_drops_a_blank_icon
    visible = lambda(&:show_setup?)
    ready = RecordingStudioDashboard::HeadingButton.new(
      label: "tests.kept_button", url: "/kept", icon: nil, http_method: nil, visible_if: nil
    )
    definition = RecordingStudioDashboard.register(:shaped) do
      row :activity, buttons: [ready, { label: "tests.new", url: "/new", icon: "", visible_if: visible }] do
        widget :metric, id: :recent, config: { name: "recent", value: [1] }
      end
    end
    buttons = compose(definition).rows.first.buttons

    assert_equal %w[tests.kept_button tests.new], buttons.map(&:label)
    assert_nil buttons.last.icon
    assert_equal visible, buttons.last.visible_if
  end

  def test_heading_button_requires_a_label_and_a_url
    error = assert_raises(ArgumentError) do
      RecordingStudioDashboard.register(:blank_button) do
        row :activity, buttons: [{ url: "/new" }] do
          widget :metric, id: :recent, config: { name: "recent", value: [1] }
        end
      end
    end

    assert_match(/unknown button/, error.message)
  end

  def test_unknown_heading_button_method_raises
    error = assert_raises(ArgumentError) do
      RecordingStudioDashboard.register(:bad_method) do
        row :activity, buttons: [{ label: "tests.new", url: "/new", method: :foo }] do
          widget :metric, id: :recent, config: { name: "recent", value: [1] }
        end
      end
    end

    assert_match(/unknown method :foo/, error.message)
  end

  def test_heading_buttons_must_be_a_list
    error = assert_raises(ArgumentError) do
      RecordingStudioDashboard.register(:bad_buttons) do
        row :activity, buttons: { label: "tests.new", url: "/new" } do
          widget :metric, id: :recent, config: { name: "recent", value: [1] }
        end
      end
    end

    assert_match(/unknown buttons/, error.message)
  end

  def test_row_title_size_defaults_to_lg
    definition = RecordingStudioDashboard.register(:default_size) do
      row :studio, title: :"tests.studio", description: "tests.main_room" do
        widget :metric, id: :downloads, config: { name: "downloads", value: 4 }
      end
    end
    row = compose(definition).rows.first

    assert_equal :lg, row.title_size
    assert_equal "tests.main_room", row.description
    assert_equal "tests.studio", row.title
  end

  def test_row_title_size_can_override_the_dashboard_default
    definition = RecordingStudioDashboard.register(:sized) do
      row_title_size :md
      row :studio, title: "tests.studio" do
        widget :metric, id: :downloads, config: { name: "downloads", value: 4 }
      end
      row :stats, title: "tests.stats", title_size: :sm, description: "tests.downloads" do
        widget :metric, id: :views, config: { name: "views", value: 1 }
      end
    end
    rows = compose(definition).rows

    assert_equal %i[md sm], rows.map(&:title_size)
    assert_equal [nil, "tests.downloads"], rows.map(&:description)
  end

  def test_unknown_row_title_size_raises
    error = assert_raises(ArgumentError) do
      RecordingStudioDashboard.register(:bad_size) do
        row :studio, title: "tests.studio", title_size: :xl do
          widget :metric, id: :downloads, config: { name: "downloads", value: 4 }
        end
      end
    end

    assert_match(/unknown title size :xl/, error.message)
  end

  def test_unknown_dashboard_row_title_size_raises
    error = assert_raises(ArgumentError) do
      RecordingStudioDashboard.register(:bad_default) do
        row_title_size "huge"
      end
    end

    assert_match(/unknown title size "huge"/, error.message)
  end

  def test_title_size_must_be_a_size_name
    error = assert_raises(ArgumentError) do
      RecordingStudioDashboard.register(:bad_number) { row_title_size 1 }
    end

    assert_match(/unknown title size 1/, error.message)
  end

  def test_layout_hash_accepts_row_title_size_and_description
    definition = RecordingStudioDashboard.definition_from_layout(
      "board-sized",
      {
        "row_title_size" => "md",
        "rows" => [
          {
            "id" => "saved",
            "title" => "tests.saved",
            "description" => "tests.from_board",
            "title_size" => "sm",
            "placements" => [{
              "id" => "saved_downloads", "widget" => "metric", "span" => 12,
              "config" => { "name" => "saved", "value" => 7 }
            }]
          },
          {
            "id" => "other",
            "title" => "tests.other",
            "placements" => [{
              "id" => "other_views", "widget" => "metric", "span" => 12,
              "config" => { "name" => "other", "value" => 2 }
            }]
          }
        ]
      }
    )
    rows = compose(definition).rows

    assert_equal %i[sm md], rows.map(&:title_size)
    assert_equal ["tests.from_board", nil], rows.map(&:description)
  end

  def test_layout_hash_rejects_an_unknown_title_size
    error = assert_raises(ArgumentError) do
      RecordingStudioDashboard.definition_from_layout(
        "board-bad-size",
        { "rows" => [{ "id" => "saved", "title_size" => "banner", "placements" => [] }] }
      )
    end

    assert_match(/unknown title size "banner"/, error.message)
  end

  def test_personalised_override_keeps_title_size_and_description
    definition = RecordingStudioDashboard.register(:personal_size, policy: :personalised) do
      row :studio, title: "tests.studio", description: "tests.kept_description", title_size: :sm do
        widget :metric, id: :downloads, span: 6, mandatory: true, config: { name: "downloads", value: 4 }
        widget :setup, id: :setup, span: 6, config: { name: "steps", value: "steps" }
      end
    end
    overrides = RecordingStudioDashboard::Overrides.parse("hidden_placements" => ["setup"])
    row = compose(definition, overrides).rows.first

    assert_equal :sm, row.title_size
    assert_equal "tests.kept_description", row.description
    assert_equal [:downloads], row.widgets.map(&:id)
  end

  def test_a_later_row_stays_unprepared_until_a_widget_opts_into_eager
    definition = RecordingStudioDashboard.register(:deferred) do
      row :studio do
        widget :metric, id: :downloads, config: { name: "downloads", value: 4 }
      end
      row :stats do
        widget :metric, id: :later, config: { name: "later", value: 2 }
        widget :metric, id: :kept, loading: :eager, config: { name: "kept", value: 3 }
      end
    end
    rows = compose(definition).rows

    assert_equal %w[downloads kept], @context.loaded
    assert_nil rows[1].widgets.first.preparation
    assert_equal :eager, rows[1].widgets.last.loading
    assert_equal 3, rows[1].widgets.last.preparation.data
  end

  def test_loading_lazy_skips_prepare_on_the_first_row
    definition = RecordingStudioDashboard.register(:held) do
      row :studio do
        widget :metric, id: :downloads, loading: :lazy, config: { name: "downloads", value: 4 }
      end
    end
    widget = compose(definition).rows.first.widgets.first

    assert_empty @context.loaded
    assert_equal :lazy, widget.loading
    assert_nil widget.preparation
  end

  def test_unknown_loading_raises_when_the_widget_is_placed
    error = assert_raises(ArgumentError) do
      RecordingStudioDashboard.register(:bad_loading) do
        row :studio do
          widget :metric, loading: :soon, config: { name: "downloads", value: 4 }
        end
      end
    end

    assert_match(/unknown loading :soon/, error.message)
  end

  def test_a_deferred_widget_keeps_the_row_action_without_prepare
    definition = RecordingStudioDashboard.register(:below) do
      row :studio do
        widget :metric, id: :downloads, config: { name: "downloads", value: 4 }
      end
      row :activity, title: "tests.activity", action: { label: "tests.view_all", url: "/all" } do
        widget :metric, id: :recent, config: { name: "recent", value: [1] }
      end
    end
    row = compose(definition).rows.last

    assert_equal "tests.view_all", row.action.label
    refute_includes @context.loaded, "recent"
  end

  def test_admit_returns_one_visible_widget_without_preparing_it
    definition = register_home
    admitted = RecordingStudioDashboard::Composer.admit(
      definition: definition, context: @context, placement_id: :recent
    )

    assert_equal :recent, admitted.id
    assert_nil admitted.preparation
    assert_empty @context.loaded
  end

  def test_admit_refuses_a_widget_the_context_cannot_see
    @context = Context.new(allow_metrics: false)
    admitted = RecordingStudioDashboard::Composer.admit(
      definition: register_home, context: @context, placement_id: :recent
    )

    assert_equal :forbidden, admitted
    assert_empty @context.loaded
  end

  def test_overrides_store_only_the_delta
    overrides = RecordingStudioDashboard::Overrides.parse("hidden_placements" => ["setup"])

    assert_equal({ "hidden_placements" => ["setup"] }, overrides.to_h)
    refute overrides.to_h.key?("rows")
  end

  private

  def register_home
    RecordingStudioDashboard.register(:home) do
      row :studio, title: "tests.studio" do
        widget :metric, id: :downloads, span: 6, config: { name: "downloads", value: 4 }
        widget :setup, id: :setup, span: 6, config: { name: "steps", value: "steps" }, visible_if: :show_setup?
      end
      row :stats, title: "tests.stats" do
        widget :metric, id: :recent, span: 12, config: { name: "recent", value: [1, 2, 3] }
      end
    end
  end

  def compose(definition, overrides = RecordingStudioDashboard::Overrides.none)
    RecordingStudioDashboard::Composer.call(definition: definition, context: @context, overrides: overrides)
  end
end
