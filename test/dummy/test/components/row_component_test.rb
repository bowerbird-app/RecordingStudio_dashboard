# frozen_string_literal: true

require "test_helper"

class RowComponentTest < ViewComponent::TestCase
  test "heading renders when the row has only custom buttons" do
    doc = render_row(title: nil, action: nil, buttons: [button("dummy.actions.new", "/new")])

    assert_equal ["New"], labels(doc)
    assert_medium_heading_buttons(doc)
    assert_empty doc.css("[data-dashboard-row=notes] .fp-section-title")
    assert_empty doc.css("[data-dashboard-row=notes] .fp-on-backdrop [data-fp-style=default]")
  end

  test "the view more action uses a medium button" do
    doc = render_row(
      title: "dummy.rows.activity",
      action: RecordingStudioDashboard::HeadingAction.new(label: "dummy.actions.view_all", url: "/all")
    )

    assert_equal ["View all"], labels(doc)
    assert_medium_heading_buttons(doc)
  end

  test "custom buttons render before the view more action" do
    doc = render_row(
      title: "dummy.rows.activity",
      action: RecordingStudioDashboard::HeadingAction.new(label: "dummy.actions.view_all", url: "/all"),
      buttons: [
        button("dummy.actions.new", "/new", icon: "plus", method: :post),
        button("dummy.actions.edit", "/edit")
      ]
    )

    assert_equal ["New", "Edit", "View all"], labels(doc)
    assert_medium_heading_buttons(doc)
    link = doc.at_css("[data-dashboard-row=notes] a[href='/new'][data-method=post]")
    assert link
    svg = link.at_css("svg")
    assert svg
    assert_nil svg["data-flat-pack--icon-name-value"]
    assert_equal "M12 4.5v15m7.5-7.5h-15", svg.at_css("path")["d"]
    assert_equal "Recent activity", doc.at_css("[data-dashboard-row=notes] .fp-section-title.fp-on-backdrop").text.squish
    assert_empty doc.css("[data-dashboard-row=notes] .fp-on-backdrop [data-fp-style=default]")
  end

  test "the section title stays large and has no subtitle by default" do
    doc = render_row(title: "dummy.rows.statistics")
    heading = doc.at_css("[data-dashboard-row=notes] .fp-section-title h2")

    assert_includes heading["class"], "fp-type-section"
    refute_includes heading["class"], "fp-type-section--md"
    refute_includes heading["class"], "fp-type-section--sm"
    assert_empty doc.css("[data-dashboard-row=notes] .fp-section-title p")
  end

  test "a small title renders the description as the subtitle" do
    doc = render_row(
      title: "dummy.rows.statistics",
      title_size: :sm,
      description: "dummy.rows.statistics_description"
    )
    heading = doc.at_css("[data-dashboard-row=notes] .fp-section-title h2")

    assert_equal "Statistics", heading.text
    assert_includes heading["class"], "fp-type-section--sm"
    assert_equal "Downloads and views from this studio.", doc.at_css("[data-dashboard-row=notes] .fp-section-title p").text
  end

  test "a blank description does not render a subtitle" do
    doc = render_row(title: "dummy.rows.statistics", description: "   ")

    assert_empty doc.css("[data-dashboard-row=notes] .fp-section-title p")
  end

  test "a deferred hide row names each cell and watches for the last one" do
    doc = render_row(widgets: [lazy_widget(:quiet_messages, :hide), lazy_widget(:kept_card, :message)])
    section = doc.at_css("section")

    assert_equal "recording-studio-dashboard--row", section["data-controller"]
    quiet = doc.at_css("#recording_studio_dashboard_cell_columns_quiet_messages")
    kept = doc.at_css("#recording_studio_dashboard_cell_columns_kept_card")
    assert_equal "quiet_messages", quiet["data-dashboard-cell"]
    assert_equal "kept_card", kept["data-dashboard-cell"]
    assert_includes quiet["class"], "lg:col-span-6"
    assert_includes kept["class"], "lg:col-span-6"
  end

  test "a deferred message row keeps its cells without the row controller" do
    doc = render_row(widgets: [lazy_widget(:empty_items, :message)])

    assert_nil doc.at_css("section")["data-controller"]
    assert doc.at_css("#recording_studio_dashboard_cell_columns_empty_items")
  end

  test "a description without a title is not rendered" do
    doc = render_row(title: nil, description: "Kept off the page")

    assert_empty doc.css(".fp-section-title")
    refute_includes doc.text, "Kept off the page"
  end

  private

  def labels(doc)
    heading_buttons(doc).map { |node| node.text.squish }
  end

  def heading_buttons(doc)
    doc.css("[data-dashboard-row=notes] a[data-fp-style=default]")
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

  def render_row(widgets: [], **)
    render_inline(component(widgets: widgets, **))
    Nokogiri::HTML.fragment(rendered_content)
  end

  def component(title: nil, action: nil, buttons: [], description: nil, title_size: :lg, widgets: [])
    row = RecordingStudioDashboard::LaidRow.new(
      id: :notes,
      title: title,
      description: description,
      title_size: title_size,
      action: action,
      buttons: buttons,
      spacing: :lg,
      widgets: widgets,
      empty_state: RecordingStudioDashboard::EmptyState.hide
    )
    RecordingStudioDashboard::RowComponent.new(row: row, context: Object.new, dashboard_id: :columns)
  end

  def lazy_widget(id, policy)
    RecordingStudioDashboard::LaidWidget.new(
      id: id,
      widget: :recent_items,
      span: 6,
      component: Demo::RecentItemsComponent,
      config: {},
      preparation: nil,
      empty_state: RecordingStudioDashboard::EmptyState.coerce(policy, message: "dummy.widgets.recent_items_empty"),
      loading: :lazy
    )
  end

  def button(label, url, icon: nil, method: nil)
    RecordingStudioDashboard::HeadingButton.new(
      label: label, url: url, icon: icon, http_method: method, visible_if: nil
    )
  end
end
