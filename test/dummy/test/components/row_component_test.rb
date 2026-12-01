# frozen_string_literal: true

require "test_helper"

class RowComponentTest < ViewComponent::TestCase
  test "heading renders when the row has only custom buttons" do
    doc = render_row(title: nil, action: nil, buttons: [button("dummy.actions.new", "/new")])

    assert_equal ["New"], labels(doc)
    assert_empty doc.css("[data-dashboard-row=notes] .fp-section-title")
    assert_empty doc.css("[data-dashboard-row=notes] .fp-on-backdrop [data-fp-style=default]")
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

  test "a description without a title is not rendered" do
    doc = render_row(title: nil, description: "Kept off the page")

    assert_empty doc.css(".fp-section-title")
    refute_includes doc.text, "Kept off the page"
  end

  private

  def render_row(...)
    render_inline(component(...))
    Nokogiri::HTML.fragment(rendered_content)
  end

  def labels(doc)
    doc.css("[data-dashboard-row=notes] a[data-fp-style=default]").map { |node| node.text.squish }
  end

  def component(title:, action: nil, buttons: [], description: nil, title_size: :lg)
    row = RecordingStudioDashboard::LaidRow.new(
      id: :notes,
      title: title,
      description: description,
      title_size: title_size,
      action: action,
      buttons: buttons,
      spacing: :lg,
      widgets: [],
      empty_state: RecordingStudioDashboard::EmptyState.hide
    )
    RecordingStudioDashboard::RowComponent.new(row: row, context: Object.new)
  end

  def button(label, url, icon: nil, method: nil)
    RecordingStudioDashboard::HeadingButton.new(
      label: label, url: url, icon: icon, http_method: method, visible_if: nil
    )
  end
end
