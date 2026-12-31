# frozen_string_literal: true

require "test_helper"

class CopyTest < ViewComponent::TestCase
  class QuietWidget < ViewComponent::Base
    def initialize(context:, config:, preparation:)
      super()
    end

    def call
      ""
    end
  end

  setup do
    @available_locales = I18n.available_locales
    current = Array(@available_locales)
    current = [:en] if current.empty?
    I18n.available_locales = current | [:es]
    I18n.backend.store_translations(
      :es,
      recording_studio_dashboard: {
        rows: { empty: "Nada en esta sección" },
        widgets: { empty: "Nada que mostrar", error: "Este widget no se pudo mostrar." }
      },
      dummy: {
        rows: {
          activity: "Actividad reciente",
          statistics: "Estadísticas",
          statistics_description: "Descargas y vistas de este estudio."
        },
        actions: { new: "Nuevo", edit: "Editar", view_all: "Ver todo" }
      }
    )
  end

  teardown do
    I18n.available_locales = @available_locales
  end

  test "the engine loads the gem fallback copy" do
    locale = RecordingStudioDashboard::Engine.root.join("config/locales/en.yml").to_s
    assert_includes I18n.load_path, locale
    assert_equal "Nothing in this section", I18n.t("recording_studio_dashboard.rows.empty")
    assert_equal "Nothing to show yet", I18n.t("recording_studio_dashboard.widgets.empty")
    assert_equal "This widget could not be displayed.", I18n.t("recording_studio_dashboard.widgets.error")
  end

  test "a host locale can override a gem fallback" do
    I18n.backend.store_translations(:en, recording_studio_dashboard: { rows: { empty: "Host empty" } })

    assert_equal "Host empty", I18n.t("recording_studio_dashboard.rows.empty")
  ensure
    I18n.backend.store_translations(
      :en,
      recording_studio_dashboard: { rows: { empty: "Nothing in this section" } }
    )
  end

  test "row copy follows the request locale" do
    row = activity_row

    I18n.with_locale(:en) do
      doc = render_component(RecordingStudioDashboard::RowComponent.new(row: row, context: Object.new))
      assert_equal "Recent activity", heading(doc)
      assert_equal "Downloads and views from this studio.", subtitle(doc)
      assert_equal ["New", "Edit", "View all"], labels(doc)
      assert_medium_heading_buttons(doc)
    end

    I18n.with_locale(:es) do
      doc = render_component(RecordingStudioDashboard::RowComponent.new(row: row, context: Object.new))
      assert_equal "Actividad reciente", heading(doc)
      assert_equal "Descargas y vistas de este estudio.", subtitle(doc)
      assert_equal ["Nuevo", "Editar", "Ver todo"], labels(doc)
      assert_medium_heading_buttons(doc)
      refute_includes doc.text, "Recent activity"
    end
  end

  test "a missing row key raises instead of showing the key" do
    I18n.with_locale(:es) do
      error = assert_raises(I18n::MissingTranslationData) do
        render_component(RecordingStudioDashboard::RowComponent.new(row: activity_row(title: "dummy.rows.not_a_real_key"),
                                                                    context: Object.new))
      end
      assert_includes error.message, "dummy.rows.not_a_real_key"
    end
  end

  test "empty rows and widgets use the gem fallback keys" do
    I18n.with_locale(:en) do
      assert_includes render_component(empty_row).text, "Nothing in this section"
      assert_includes render_component(empty_frame).text, "Nothing to show yet"
      assert_includes render_component(failed_frame).text, "This widget could not be displayed."
    end

    I18n.with_locale(:es) do
      assert_includes render_component(empty_row).text, "Nada en esta sección"
      refute_includes render_component(empty_row).text, "Nothing in this section"
      assert_includes render_component(empty_frame).text, "Nada que mostrar"
      assert_includes render_component(failed_frame).text, "Este widget no se pudo mostrar."
    end
  end

  test "a widget empty message key is translated at render" do
    widget = laid_widget(message: "dummy.widgets.recent_items_empty")

    I18n.with_locale(:en) do
      assert_includes render_component(frame(widget)).text, "No recent items yet"
    end

    I18n.with_locale(:es) do
      I18n.backend.store_translations(:es, dummy: { widgets: { recent_items_empty: "Aún no hay elementos" } })
      doc = render_component(frame(widget))
      assert_includes doc.text, "Aún no hay elementos"
      refute_includes doc.text, "No recent items yet"
    end
  end

  private

  def render_component(component)
    render_inline(component)
    Nokogiri::HTML.fragment(rendered_content)
  end

  def heading(doc)
    doc.at_css(".fp-section-title h2").text
  end

  def subtitle(doc)
    doc.at_css(".fp-section-title p").text
  end

  def labels(doc)
    heading_buttons(doc).map { |node| node.text.squish }
  end

  def heading_buttons(doc)
    doc.css("a[data-fp-style=default]")
  end

  def assert_medium_heading_buttons(doc)
    buttons = heading_buttons(doc)
    refute_empty buttons

    buttons.each do |button|
      assert_includes button["class"], "px-[var(--control-padding-x-md)]"
      assert_includes button["class"], "py-[var(--control-padding-y-md)]"
      refute_includes button["class"], "px-[var(--control-padding-x-sm)]"
      refute_includes button["class"], "py-[var(--control-padding-y-sm)]"
      refute_includes button["class"], "fp-type-size-sm"
    end
  end

  def activity_row(title: "dummy.rows.activity")
    RecordingStudioDashboard::LaidRow.new(
      id: :notes,
      title: title,
      description: "dummy.rows.statistics_description",
      title_size: :lg,
      action: RecordingStudioDashboard::HeadingAction.new(label: "dummy.actions.view_all", url: "/all"),
      buttons: [
        RecordingStudioDashboard::HeadingButton.new(
          label: "dummy.actions.new", url: "/new", icon: nil, http_method: nil, visible_if: nil
        ),
        RecordingStudioDashboard::HeadingButton.new(
          label: "dummy.actions.edit", url: "/edit", icon: nil, http_method: nil, visible_if: nil
        )
      ],
      spacing: :lg,
      widgets: [content_widget],
      empty_state: RecordingStudioDashboard::EmptyState.hide
    )
  end

  def content_widget
    RecordingStudioDashboard::LaidWidget.new(
      id: :note,
      widget: :note,
      span: 12,
      component: QuietWidget,
      config: {},
      preparation: RecordingStudioDashboard::Preparation.content({}),
      empty_state: RecordingStudioDashboard::EmptyState.hide,
      loading: :eager
    )
  end

  def empty_row
    row = RecordingStudioDashboard::LaidRow.new(
      id: :vacant,
      title: nil,
      description: nil,
      title_size: :lg,
      action: nil,
      buttons: [],
      spacing: :lg,
      widgets: [],
      empty_state: RecordingStudioDashboard::EmptyState.coerce(:message)
    )
    RecordingStudioDashboard::RowComponent.new(row: row, context: Object.new)
  end

  def empty_frame
    frame(laid_widget)
  end

  def laid_widget(message: nil)
    RecordingStudioDashboard::LaidWidget.new(
      id: :quiet,
      widget: :note,
      span: 12,
      component: QuietWidget,
      config: {},
      preparation: RecordingStudioDashboard::Preparation.empty(message: message),
      empty_state: RecordingStudioDashboard::EmptyState.coerce(:message),
      loading: :eager
    )
  end

  def failed_frame
    widget = RecordingStudioDashboard::LaidWidget.new(
      id: :broken,
      widget: :note,
      span: 12,
      component: QuietWidget,
      config: {},
      preparation: RecordingStudioDashboard::Preparation.error(RuntimeError.new("nope")),
      empty_state: RecordingStudioDashboard::EmptyState.hide,
      loading: :eager
    )
    frame(widget)
  end

  def frame(widget)
    RecordingStudioDashboard::WidgetFrameComponent.new(widget: widget, context: Object.new)
  end
end
