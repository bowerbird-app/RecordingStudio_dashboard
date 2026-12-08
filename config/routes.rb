# frozen_string_literal: true

RecordingStudioDashboard::Engine.routes.draw do
  root "home#index"
  get "dashboards/:dashboard_id/widgets/:id", to: "widgets#show", as: :widget
end
