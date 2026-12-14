# frozen_string_literal: true

# Engine controllers inherit "::ApplicationController".
# Set config.parent_controller here when the host controller has another name.
# This initializer runs before those controllers load.
#
# RecordingStudioDashboard.configure do |config|
#   config.parent_controller = "::ApplicationController"
#   config.widget_cache_expires_in = 12.hours
#   config.context_builder = lambda do |definition:, controller:, actor:|
#     # Same context the page passes to component / present.
#   end
# end

# Register widgets and dashboards from the host. Installing the gem registers none.
# RecordingStudioDashboard.register(:home) do
#   row :main, title: "dashboards.home.overview" do
#     widget :overview, span: 12
#   end
# end
