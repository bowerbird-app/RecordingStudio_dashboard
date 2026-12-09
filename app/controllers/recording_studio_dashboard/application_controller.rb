# frozen_string_literal: true

module RecordingStudioDashboard
  class ApplicationController < RecordingStudioDashboard.configuration.parent_class
    protect_from_forgery with: :exception

    recording_studio_layout { RecordingStudioDashboard.configuration.layout }
  end
end
