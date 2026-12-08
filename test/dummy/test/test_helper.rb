# frozen_string_literal: true

ENV["RAILS_ENV"] ||= "test"

require_relative "../config/environment"
require "rails/test_help"

module DashboardPrepareTracker
  def prepare(context, config)
    bucket = Thread.current[:dashboard_prepares]
    bucket << name if bucket
    super
  end
end

[
  Demo::OverviewComponent,
  Demo::ChecklistComponent,
  Demo::RecentItemsComponent,
  Demo::MetricComponent
].each do |component|
  component.singleton_class.prepend(DashboardPrepareTracker)
end
