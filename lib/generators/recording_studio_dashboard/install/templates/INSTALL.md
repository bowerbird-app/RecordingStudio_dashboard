RecordingStudioDashboard install complete.

Next steps:

1. Review config/initializers/recording_studio_dashboard.rb and set any required options.
2. If you use environment-specific settings, create config/recording_studio_dashboard.yml.
3. Install the engine migrations with `bin/rails generate recording_studio_dashboard:migrations`.
4. Apply the migrations with `bin/rails db:migrate`.
5. Run `bin/rails tailwindcss:build` if you use Tailwind CSS.
6. Mount routes are added at the configured mount path. Engine controllers inherit the host ApplicationController, so host auth, layout, and current actor integration apply. Set `config.context_builder` for lazy widget frames. Set `config.parent_controller` when that parent is not `::ApplicationController`.
7. Keep strict recordable declarations enabled and add `recording_studio_recordable(...)` to every configured recordable before running `RecordingStudio.validate_recordable_declarations!`.