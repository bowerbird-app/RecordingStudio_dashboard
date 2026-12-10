# frozen_string_literal: true

Dir[Rails.root.join("app/components/demo/**/*.rb")].each { |file| require file }

RecordingStudioDashboard.register_widget(
  :overview,
  component: Demo::OverviewComponent,
  title: "dummy.widgets.overview",
  default_span: 6
)

RecordingStudioDashboard.register_widget(
  :checklist,
  component: Demo::ChecklistComponent,
  title: "dummy.widgets.checklist",
  default_span: 6
)

RecordingStudioDashboard.register_widget(
  :recent_items,
  component: Demo::RecentItemsComponent,
  title: "dummy.widgets.recent_items",
  default_span: 12,
  options: %i[limit display source],
  empty: :message,
  empty_message: "dummy.widgets.recent_items_empty"
)

RecordingStudioDashboard.register_widget(
  :metric,
  component: Demo::MetricComponent,
  title: "dummy.widgets.metric",
  default_span: 6,
  options: %i[label value],
  empty: :message,
  empty_message: "dummy.widgets.metric_empty",
  permission: ->(context) { context.permit_metrics? }
)

RecordingStudioDashboard.register(:home) do
  header component: Demo::GreetingComponent

  row :studio, title: "dummy.rows.studio" do
    widget :overview, span: 6, mandatory: true
    widget :checklist, span: 6 do
      visible_if :onboarding_incomplete?
    end
  end

  row :activity, title: "dummy.rows.activity",
      action: { label: "dummy.actions.view_all", url: "/dashboards/carousel" },
      buttons: [{ label: "dummy.actions.new", url: "/dashboards/expanded" }],
      visible_if: :show_activity? do
    widget :recent_items, span: 12, config: { limit: 3, display: :grid }
  end

  row :stats, title: "dummy.rows.statistics", title_size: :sm,
      description: "dummy.rows.statistics_description" do
    widget :metric, id: :downloads, span: 6, config: { label: "Downloads", value: 128 }
    widget :metric, id: :views, span: 6, config: { label: "Views", value: 960 }
  end
end

RecordingStudioDashboard.register(:carousel) do
  header component: Demo::GreetingComponent

  row :activity, title: "dummy.rows.activity" do
    widget :recent_items, span: 12, config: { limit: 4, display: :carousel }
  end

  row :stats, title: "dummy.rows.statistics" do
    widget :metric, id: :carousel_downloads, span: 6, config: { label: "Downloads", value: 128 }
    widget :metric, id: :carousel_views, span: 6, config: { label: "Views", value: 0 }
  end
end

RecordingStudioDashboard.register(:empty) do
  header component: Demo::GreetingComponent

  row :gone, title: "dummy.rows.seasonal", visible_if: :never? do
    widget :overview, id: :seasonal_overview, span: 12
  end

  row :cleared, title: "dummy.rows.cleared" do
    widget :checklist, id: :hidden_checklist, visible_if: :never?
  end

  row :vacant, title: "dummy.rows.vacant",
      action: { label: "dummy.actions.view_all", url: "/dashboards/carousel" },
      empty: { policy: :message, message: "dummy.rows.vacant_empty" } do
    widget :recent_items, id: :empty_items, span: 12, config: { limit: 3, display: :grid, source: "empty" }
  end
end

RecordingStudioDashboard.register(:columns) do
  header component: Demo::GreetingComponent

  row :messages, title: "dummy.rows.messages", collapse: :preserve do
    widget :recent_items, id: :quiet_messages, span: 6, loading: :lazy, empty: :hide,
                          config: { limit: 3, display: :grid, source: "empty" }
    widget :overview, id: :kept_card, span: 6, loading: :lazy
  end

  row :quiet_week, title: "dummy.rows.quiet_week", collapse: :preserve do
    widget :recent_items, id: :quiet_left, span: 6, loading: :lazy, empty: :hide,
                          config: { limit: 3, display: :grid, source: "empty" }
    widget :recent_items, id: :quiet_right, span: 6, loading: :lazy, empty: :hide,
                          config: { limit: 3, display: :grid, source: "empty" }
  end
end

# Engine controllers inherit this app's ApplicationController.
# parent_controller stays at its default, "::ApplicationController".
RecordingStudioDashboard.configure do |config|
  config.context_builder = lambda do |definition:, actor:, **|
    Demo::DashboardContext.for(definition.id, actor)
  end

  config.definition_finder = lambda do |id|
    board = StudioBoard.find_by(id: id.to_s)
    return if board.nil?

    RecordingStudioDashboard.definition_from_layout(
      board.id,
      board.layout,
      header: Demo::GreetingComponent
    )
  end
end

RecordingStudioDashboard.register(:personalised, policy: :personalised) do
  header component: Demo::GreetingComponent

  row :studio, title: "dummy.rows.studio" do
    widget :overview, span: 6, mandatory: true
    widget :checklist, span: 6 do
      visible_if :onboarding_incomplete?
    end
  end

  row :activity, title: "dummy.rows.activity" do
    widget :recent_items, id: :personal_items, span: 12, config: { limit: 3, display: :grid }
  end

  row :stats, title: "dummy.rows.statistics" do
    widget :metric, id: :personal_downloads, span: 6, config: { label: "Downloads", value: 128 }
    widget :metric, id: :personal_views, span: 6, config: { label: "Views", value: 960 }
  end
end
