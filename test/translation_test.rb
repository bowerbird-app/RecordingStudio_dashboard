# frozen_string_literal: true

require "test_helper"
require "yaml"

class TranslationTest < Minitest::Test
  def setup
    RecordingStudioDashboard.reset!
  end

  def teardown
    RecordingStudioDashboard.reset!
  end

  def test_symbol_and_dotted_string_keys_are_stored_and_not_translated_at_registration
    I18n.backend.store_translations(:en, tests: { studio: "Studio room" })
    definition = RecordingStudioDashboard.register(:home) do
      row :studio, title: :"tests.studio", description: "tests.studio" do
        # no widgets
      end
    end
    row = definition.rows.first

    assert_equal "tests.studio", row.title
    assert_equal "tests.studio", row.description
    assert_equal "Studio room", I18n.t("tests.studio")
  end

  def test_plain_strings_are_rejected_on_the_dsl_and_the_layout_hash
    plain = assert_raises(ArgumentError) do
      RecordingStudioDashboard.register(:bad) { row :notes, title: "Notes" }
    end
    undotted = assert_raises(ArgumentError) do
      RecordingStudioDashboard.register(:bad) { row :notes, title: "notes" }
    end
    sentence = assert_raises(ArgumentError) do
      RecordingStudioDashboard.definition_from_layout(
        "board",
        { "rows" => [{ "id" => "saved", "title" => "Saved board", "description" => "From the board" }] }
      )
    end
    blank = assert_raises(ArgumentError) do
      RecordingStudioDashboard.register(:bad) { row :notes, description: "   " }
    end

    assert_match(/translation key/, plain.message)
    assert_match(/translation key/, undotted.message)
    assert_match(/translation key/, sentence.message)
    assert_match(/translation key/, blank.message)
  end

  def test_layout_hash_stores_dotted_string_keys
    definition = RecordingStudioDashboard.definition_from_layout(
      "board",
      {
        "rows" => [{
          "id" => "saved",
          "title" => "tests.saved",
          "description" => "tests.saved_description",
          "action" => { "label" => "tests.view_all", "url" => "/all" },
          "buttons" => [{ "label" => "tests.new", "url" => "/new" }],
          "empty" => { "policy" => :message, "message" => "tests.empty" }
        }]
      }
    )
    row = definition.rows.first

    assert_equal "tests.saved", row.title
    assert_equal "tests.saved_description", row.description
    assert_equal "tests.view_all", row.action.label
    assert_equal "tests.new", row.buttons.first.label
    assert_equal "tests.empty", row.empty_state.message
  end

  def test_widget_titles_and_empty_messages_must_be_keys
    error = assert_raises(ArgumentError) do
      RecordingStudioDashboard.register_widget(:demo, component: Class.new, title: "Demo widget")
    end
    assert_match(/translation key/, error.message)

    empty_error = assert_raises(ArgumentError) do
      RecordingStudioDashboard.register_widget(
        :demo, component: Class.new, empty: :message, empty_message: "Nothing here"
      )
    end
    assert_match(/translation key/, empty_error.message)

    widget = RecordingStudioDashboard.register_widget(
      :demo,
      component: Class.new,
      title: :"widgets.demo",
      description: "widgets.demo_description",
      empty: :message,
      empty_message: "widgets.demo_empty"
    )

    assert_equal "widgets.demo", widget.title
    assert_equal "widgets.demo_description", widget.description
    assert_equal "widgets.demo_empty", widget.empty_state.message
  end

  def test_button_and_action_labels_and_preparation_messages_reject_plain_strings
    action = assert_raises(ArgumentError) do
      RecordingStudioDashboard.register(:bad) do
        row :activity, action: { label: "View all", url: "/all" }
      end
    end
    button = assert_raises(ArgumentError) do
      RecordingStudioDashboard.register(:bad) do
        row :activity, buttons: [{ label: "New", url: "/new" }]
      end
    end
    preparation = assert_raises(ArgumentError) do
      RecordingStudioDashboard::Preparation.empty(message: "No items yet")
    end

    assert_match(/translation key/, action.message)
    assert_match(/translation key/, button.message)
    assert_match(/translation key/, preparation.message)
    assert_nil RecordingStudioDashboard::Preparation.empty.message
    assert_equal "tests.none", RecordingStudioDashboard::Preparation.empty(message: :"tests.none").message
  end

  def test_english_locale_file_defines_the_fallback_copy
    path = File.expand_path("../config/locales/en.yml", __dir__)
    copy = YAML.safe_load_file(path).fetch("en").fetch("recording_studio_dashboard")

    assert_equal "Nothing in this section", copy.dig("rows", "empty")
    assert_equal "Nothing to show yet", copy.dig("widgets", "empty")
    assert_equal "This widget could not be displayed.", copy.dig("widgets", "error")
  end

  def test_i18n_initializer_adds_the_locale_file
    load_path = []
    i18n = Object.new
    i18n.define_singleton_method(:load_path) { load_path }
    i18n.define_singleton_method(:load_path=) { |value| load_path.replace(Array(value)) }
    app = Struct.new(:config).new(Struct.new(:i18n).new(i18n))
    initializer = RecordingStudioDashboard::Engine.initializers.find do |item|
      item.name == "recording_studio_dashboard.i18n"
    end

    initializer.block.call(app)

    locale = RecordingStudioDashboard::Engine.root.join("config/locales/en.yml").to_s
    assert_includes load_path, locale
  end

  def test_a_missing_key_is_not_returned_as_the_key
    key = "tests.missing.row"
    begin
      rendered = RecordingStudioDashboard::Translation.text(key)
    rescue I18n::MissingTranslationData
      raised = true
    end

    assert raised || rendered.to_s.downcase.include?("translation missing")
    refute_equal key, rendered
  end
end
