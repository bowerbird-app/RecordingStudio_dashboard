# frozen_string_literal: true

require "test_helper"

class RecordingStudioDashboardTest < Minitest::Test
  def test_version_matches_release
    assert_equal "0.12.0", ::RecordingStudioDashboard::VERSION
  end

  def test_dummy_generated_artifacts_are_gitignored_and_untracked
    root = File.expand_path("..", __dir__)
    gitignore = File.read(File.expand_path("../.gitignore", __dir__))

    assert_includes gitignore, "test/dummy/coverage/"
    refute_includes gitignore, "test/dummy/install_page.html"

    tracked = `git -C #{root} ls-files -- test/dummy/coverage`
    assert_equal "", tracked.strip

    spec = Gem::Specification.load(File.expand_path("../recording_studio_dashboard.gemspec", __dir__))
    packaged = spec.files.select { |path| path.start_with?("test/dummy/coverage/") }
    assert_empty packaged, "gemspec must not package dummy coverage (got #{packaged.inspect})"
  end

  def test_dummy_database_yml_uses_this_gem_name_for_local_fallbacks
    database_yml = File.read(File.expand_path("dummy/config/database.yml", __dir__))

    assert_includes database_yml, '{ "recording_studio_dashboard_development" }'
    assert_includes database_yml, '{ "recording_studio_dashboard_test" }'
    refute_includes database_yml, '{ "app_development" }'
    refute_includes database_yml, '{ "app_test" }'
  end

  def test_engine_exists
    assert_kind_of Class, ::RecordingStudioDashboard::Engine
  end

  def test_gemspec_pins_recording_studio_7_x_and_flat_pack_0_x
    gemspec = File.read(File.expand_path("../recording_studio_dashboard.gemspec", __dir__))

    assert_includes gemspec, 'spec.add_dependency "recording_studio", ">= 7.0", "< 8.0"'
    assert_includes gemspec, 'spec.add_dependency "flat_pack", ">= 0.1.331", "< 1.0"'
    refute_includes gemspec, '">= 6.2"'
    refute_match(/add_dependency "[^"]+", "~> 0\./, gemspec)
  end

  def test_dashboard_shell_opts_page_text_into_the_backdrop
    dashboard = File.read(File.expand_path("../app/components/recording_studio_dashboard/dashboard_component.rb",
                                           __dir__))
    row = File.read(File.expand_path("../app/components/recording_studio_dashboard/row_component.rb", __dir__))
    greeting = File.read(File.expand_path("dummy/app/components/demo/greeting_component.rb", __dir__))
    helper = File.read(File.expand_path("dummy/app/helpers/application_helper.rb", __dir__))
    dashboard_view = File.read(File.expand_path("dummy/app/views/dashboards/show.html.erb", __dir__))

    assert_includes dashboard, "fp-on-backdrop"
    assert_includes row, "fp-on-backdrop"
    assert_includes greeting, 'class: "fp-on-backdrop"'
    assert_includes helper, "style: :default"
    refute_includes helper, "style: :ghost"
    refute_includes helper, 'class: "fp-on-backdrop"'
    refute_includes dashboard_view, "fp-on-backdrop"
    refute_includes dashboard_view, "Personalised"
    refute_includes File.read(File.expand_path("dummy/app/components/demo/overview_component.rb", __dir__)),
                    "fp-on-backdrop"
  end

  def test_row_grid_uses_flatpack_item_span_hashes
    row = File.read(File.expand_path("../app/components/recording_studio_dashboard/row_component.rb", __dir__))
    frame = File.read(File.expand_path("../app/components/recording_studio_dashboard/widget_frame_component.rb",
                                       __dir__))

    assert_includes row, "FlatPack::Grid::Component.new(cols: 12, gap: @row.spacing)"
    assert_includes row, "grid.with_item(**cell_options(widget, frame))"
    assert_includes row, "WidgetFrameComponent.cell_dom_id(@dashboard_id, widget.id)"
    assert_includes row, "dashboard_cell: widget.id"
    refute_includes row, "safe_join(@row.widgets.map"
    refute_includes frame, "SPAN_CLASSES"
    refute_includes frame, "col-span-2 md:col-span-3 lg:col-span-7"
    assert_includes frame, "lg:col-span-6"
    assert_includes frame, "lg:grid-cols-12"
    assert_includes frame, "4 => { base: 2, md: 2, lg: 4 }"
    assert_includes frame, "6 => { base: 2, md: 2, lg: 6 }"
    assert_includes frame, "3 => { base: 1, md: 1, lg: 3 }"
    assert_includes frame, "12 => { base: 2, md: 4, lg: 12 }"
    assert_includes frame, "7 => { base: 2, md: 3, lg: 7 }"
    refute_includes frame, "span: 7"
    assert_includes frame, "def call"
    assert_includes frame, "cached_body"
    assert_includes frame, "def body"
  end

  def test_gemspec_excludes_cursor_config
    spec = Gem::Specification.load(File.expand_path("../recording_studio_dashboard.gemspec", __dir__))
    cursor_files = spec.files.select { |path| path == ".cursor" || path.split("/").include?(".cursor") }

    assert_empty cursor_files, "gemspec must not package .cursor/ (got #{cursor_files.inspect})"
  end

  def test_cursor_environment_is_repo_managed_without_snapshot
    path = File.expand_path("../.cursor/environment.json", __dir__)
    json = JSON.parse(File.read(path))

    assert_equal "recording-studio-dashboard", json["name"]
    assert_equal ".cursor/install.sh", json["install"]
    assert_equal ".cursor/start.sh", json["start"]
    refute json.key?("snapshot"), "snapshot pins a Personal build and skips install"
    refute json.key?("agentCanUpdateSnapshot")
  end

  def test_cursor_install_still_fetches_skills
    install_script = File.read(File.expand_path("../.cursor/install.sh", __dir__))

    assert_includes install_script, "fetch-skills.sh"
  end

  def test_dummy_gemfile_pins_verified_github_tags
    gemfile = File.read(File.expand_path("dummy/Gemfile", __dir__))

    assert_includes gemfile,
                    'gem "recording_studio", "~> 7.17", github: "bowerbird-app/RecordingStudio", tag: "v7.17.0"'
    refute_includes gemfile, 'tag: "v7.8.0"'
    refute_includes gemfile, 'tag: "v7.7.1"'
    refute_includes gemfile, 'tag: "v7.4.0"'
    refute_includes gemfile, 'tag: "v7.0.0"'
    refute_includes gemfile, 'tag: "v6.10.0"'
    refute_includes gemfile, 'tag: "v6.7.0"'
    refute_includes gemfile, 'tag: "v6.3.0"'
    refute_includes gemfile, 'tag: "v6.2.0"'
    refute_includes gemfile, 'tag: "v4.7.0"'
    refute_includes gemfile, 'tag: "v4.6.0"'
    refute_includes gemfile, 'tag: "v4.5.0"'
    assert_includes gemfile, 'github: "bowerbird-app/RecordingStudio_accessible", tag: "v0.70.0"'
    refute_includes gemfile, 'tag: "v0.55.0"'
    refute_includes gemfile, 'tag: "v0.54.0"'
    refute_includes gemfile, 'tag: "v0.45.1"'
    refute_includes gemfile, 'tag: "v0.43.1"'
    assert_includes gemfile, 'github: "bowerbird-app/RecordingStudio_trashable", tag: "v1.3.4", require: false'
    refute_includes gemfile, 'tag: "v1.2.3"'
    refute_includes gemfile, 'tag: "v1.2.0"'
    refute_includes gemfile, 'tag: "v1.0.0"'
    refute_includes gemfile, 'tag: "v0.37.0"'
    refute_includes gemfile, 'tag: "v0.14.1"'
    refute_includes gemfile, 'tag: "v0.31.0"'
    refute_includes gemfile, 'tag: "v0.14.0"'
    refute_includes gemfile, 'tag: "v0.24.0"'
    refute_includes gemfile, 'tag: "v0.12.2"'
    refute_includes gemfile, 'tag: "v0.18.0"'
    refute_includes gemfile, 'tag: "v0.17.0"'
    refute_includes gemfile, 'tag: "v0.11.4"'
    refute_includes gemfile, 'tag: "v0.10.1"'
    assert_includes gemfile, 'github: "bowerbird-app/RecordingStudio_root_switchable", tag: "v0.22.1"'
    refute_includes gemfile, 'tag: "v0.16.1"'
    refute_includes gemfile, 'tag: "v0.16.0"'
    refute_includes gemfile, 'tag: "v0.15.1"'
    refute_includes gemfile, 'tag: "v0.15.0"'
    assert_includes gemfile, 'github: "bowerbird-app/RecordingStudio_metrics", tag: "v0.11.1"'
    refute_includes gemfile, 'tag: "v0.9.2"'
    refute_includes gemfile, 'tag: "v0.9.1"'
    refute_includes gemfile, 'tag: "v0.9.0"'
    refute_includes gemfile, 'tag: "v0.8.0"'
    assert_includes gemfile, 'github: "bowerbird-app/RecordingStudio_cache", tag: "v0.10.0"'
    refute_includes gemfile, 'tag: "v0.7.1"'
    refute_includes gemfile, 'tag: "v0.7.0"'
    refute_includes gemfile, 'tag: "v0.6.3"'
    refute_includes gemfile, 'tag: "v0.7.2"'
    refute_includes gemfile, 'tag: "v0.6.2"'
    refute_includes gemfile, 'tag: "v0.5.0"'
    refute_includes gemfile, 'tag: "v0.5.1"'
    assert_includes gemfile, 'gem "flat_pack", "~> 0.5", github: "bowerbird-app/flatpack", tag: "v0.5.42"'
    refute_includes gemfile, 'tag: "v0.2.0"'
    refute_includes gemfile, 'tag: "v0.1.378"'
    refute_includes gemfile, 'tag: "v0.1.377"'
    refute_includes gemfile, 'tag: "v0.1.366"'
    refute_includes gemfile, 'tag: "v0.1.356"'
    refute_includes gemfile, 'tag: "v0.1.341"'
    assert_includes gemfile, 'gem "view_component", "4.20.0"'
    refute_includes gemfile, 'tag: "v0.1.331"'
    refute_includes gemfile, 'tag: "v0.1.315"'
    refute_includes gemfile, "recording_studio/v3.0.0"
    refute_includes gemfile, 'tag: "v4.4.0"'
    refute_includes gemfile, 'tag: "v4.3.0"'
    refute_includes gemfile, 'tag: "v4.2.2"'
    refute_includes gemfile, 'tag: "v4.2.1"'
    refute_includes gemfile, 'tag: "v4.2.0"'
    refute_includes gemfile, 'tag: "v0.1.177"'
    refute_includes gemfile, 'tag: "v0.1.133"'
    refute_includes gemfile, 'tag: "0.3.1"'

    root_gemfile = File.read(File.expand_path("../Gemfile", __dir__))
    assert_includes root_gemfile,
                    'gem "recording_studio", "~> 7.17", github: "bowerbird-app/RecordingStudio", tag: "v7.17.0"'
    refute_includes root_gemfile, 'tag: "v7.8.0"'
    refute_includes root_gemfile, 'tag: "v7.7.1"'
    refute_includes root_gemfile, 'tag: "v7.4.0"'
    refute_includes root_gemfile, 'tag: "v7.0.0"'
    refute_includes root_gemfile, 'tag: "v6.10.0"'
    assert_includes root_gemfile, 'gem "flat_pack", "~> 0.5", github: "bowerbird-app/flatpack", tag: "v0.5.42"'
    refute_includes root_gemfile, 'tag: "v0.2.0"'
    refute_includes root_gemfile, 'tag: "v0.1.378"'
    refute_includes root_gemfile, 'tag: "v0.1.377"'
    refute_includes root_gemfile, 'tag: "v0.1.366"'
    refute_includes root_gemfile, "branch:"
    refute_match(/github:.*\bref:/, root_gemfile)
  end

  def test_dummy_schema_includes_accessible_depends_on_recording_id
    schema = File.read(File.expand_path("dummy/db/schema.rb", __dir__))
    migration = File.read(
      File.expand_path(
        "dummy/db/migrate/20260911024811_add_depends_on_recording_id_to_recording_studio_accesses.rb",
        __dir__
      )
    )

    assert_includes schema, 't.uuid "root_recording_id", null: false'
    assert_includes schema, "index_rs_events_on_root_and_timeline"
    assert_includes schema, "index_rs_events_on_impersonator_and_occurred_at"
    events_migration = File.read(
      File.expand_path(
        "dummy/db/migrate/20261114090000_add_root_recording_id_to_recording_studio_events.recording_studio.rb",
        __dir__
      )
    )
    assert_includes events_migration, "add_column :recording_studio_events, :root_recording_id, :uuid"
    assert_includes schema, 't.uuid "depends_on_recording_id"'
    assert_includes schema, 't.datetime "purge_at"'
    assert_includes schema, "idx_rs_recordings_due_purge_at"
    assert_includes schema, "index_recording_studio_accesses_on_depends_on_recording_id"
    assert_includes migration, "add_column :recording_studio_accesses, :depends_on_recording_id, :uuid"
    assert_includes schema, 'create_table "recording_studio_access_invitations"'
    assert_includes schema, "idx_rs_access_invitations_token_digest"
    invitation_migration = File.read(
      File.expand_path(
        "dummy/db/migrate/20261001000011_create_recording_studio_access_invitations.rb",
        __dir__
      )
    )
    assert_includes invitation_migration, "create_table :recording_studio_access_invitations"
    assert_includes schema, 't.string "role", default: "view", null: false'
    refute_includes schema, 't.integer "role", default: 0, null: false'
    role_migration = Dir.glob(
      File.expand_path("dummy/db/migrate/*_change_recording_studio_accesses_role_to_string.rb", __dir__)
    ).max
    assert role_migration, "expected role-column migration in dummy db/migrate"
    assert_includes File.read(role_migration), "change_column :recording_studio_accesses, :role, :string"

    assert_includes schema, 'create_table "recording_studio_access_constraints"'
    assert_includes schema, 'create_table "recording_studio_access_rules"'
    assert_includes schema, "index_recording_studio_access_constraints_on_action"
    assert_includes schema, "index_recording_studio_access_rules_on_action"
    constraint_migration = Dir.glob(
      File.expand_path("dummy/db/migrate/*_create_recording_studio_access_constraints.rb", __dir__)
    ).max
    rule_migration = Dir.glob(
      File.expand_path("dummy/db/migrate/*_create_recording_studio_access_rules.rb", __dir__)
    ).max
    assert constraint_migration, "expected access constraints migration in dummy db/migrate"
    assert rule_migration, "expected access rules migration in dummy db/migrate"
    assert_includes File.read(constraint_migration), "create_table :recording_studio_access_constraints"
    assert_includes File.read(rule_migration), "create_table :recording_studio_access_rules"
  end

  def test_template_does_not_ship_copied_core_hooks_or_base_service
    refute File.exist?(File.expand_path("../lib/recording_studio_dashboard/hooks.rb", __dir__))
    refute File.exist?(File.expand_path("../lib/recording_studio_dashboard/services/base_service.rb", __dir__))
    refute File.exist?(File.expand_path("../lib/recording_studio_dashboard/services/example_service.rb", __dir__))
  end

  def test_installing_the_gem_does_not_register_a_capability_mixin
    refute File.exist?(File.expand_path("../lib/recording_studio_dashboard/capabilities/example.rb", __dir__))
    refute defined?(RecordingStudio::Capabilities::Example)
    assert_empty RecordingStudio.configuration.enabled_recordable_types_for(:example)
  end

  def test_engine_application_controller_uses_recording_studio_layout
    controller_source = File.read(
      File.expand_path("../app/controllers/recording_studio_dashboard/application_controller.rb", __dir__)
    )

    assert_includes controller_source, "recording_studio_layout { RecordingStudioDashboard.configuration.layout }"
    assert_includes controller_source, "RecordingStudioDashboard.configuration.parent_class"
    refute_includes controller_source, "< ActionController::Base"
    refute_includes controller_source, "RecordingStudio::DEFAULT_LAYOUT"
    refute_includes controller_source, 'layout "application"'
    refute_includes controller_source, "UsesDefaultLayout"
    refute File.exist?(File.expand_path("dummy/config/initializers/flatpack_compat.rb", __dir__))
  end

  def test_dummy_app_uses_recording_studio_default_layout
    application_controller_path = File.expand_path("dummy/app/controllers/application_controller.rb", __dir__)
    controller_source = File.read(application_controller_path)

    assert_includes controller_source, "recording_studio_layout"
    assert_includes controller_source, "RecordingStudio::DEFAULT_LAYOUT"
    assert_includes controller_source, "devise_controller? ? \"application\""
    refute_includes controller_source, "UsesDefaultLayout"
    refute_includes controller_source, "flat_pack_sidebar"
    refute File.exist?(File.expand_path("dummy/app/views/layouts/flat_pack_sidebar.html.erb", __dir__))
    refute File.exist?(File.expand_path("dummy/app/views/layouts/flat_pack/_sidebar.html.erb", __dir__))
  end

  def test_dummy_login_layout_keeps_flatpack_assets_without_tight_main_offset
    application_layout = File.read(File.expand_path("dummy/app/views/layouts/application.html.erb", __dir__))

    assert_includes application_layout, '<html data-theme="rounded">'
    assert_includes application_layout, 'stylesheet_link_tag "flat_pack/variables"'
    assert_includes application_layout, 'stylesheet_link_tag "flat_pack/application"'
    assert_includes application_layout, 'stylesheet_link_tag "flat_pack/rich_text"'
    assert_includes application_layout, "javascript_importmap_tags"
    assert_includes application_layout, "min-h-screen"
    refute_includes application_layout, "mt-28"
    refute_includes application_layout, "flat_pack_sidebar"

    importmap = File.read(File.expand_path("dummy/config/importmap.rb", __dir__))
    install_page = File.read(File.expand_path("dummy/install_page.html", __dir__))
    refute_includes importmap, "flat_pack/heroicons"
    refute_includes importmap, "icon_controller"
    refute_includes install_page, "flat_pack/heroicons"
    refute_includes install_page, "icon_controller"
    refute_includes install_page, "flat-pack--icon"
  end

  def test_dummy_tailwind_keeps_flatpack_theme_selection_in_flatpack
    tailwind_source = File.read(File.expand_path("dummy/app/assets/tailwind/application.css", __dir__))

    assert_includes tailwind_source, "../../../vendor/engines/flat_pack/app/components"
    assert_includes tailwind_source, "../../../vendor/engines/recording_studio/app/views"
    refute_includes tailwind_source, "vendor/bundle/**/flatpack/app/components"
    refute_includes tailwind_source, "recordingstudio-*"
    refute_includes tailwind_source, "@theme"
    refute_includes tailwind_source, ":root {"
    refute_includes tailwind_source, "--color-fp-primary"

    head_partial = File.read(
      File.expand_path("dummy/app/views/recording_studio/_default_layout_head.html.erb", __dir__)
    )
    assert_includes head_partial, 'stylesheet_link_tag "flat_pack/application"'

    rake_task = File.read(File.expand_path("dummy/lib/tasks/tailwindcss.rake", __dir__))
    assert_includes rake_task, "FlatPack::Engine.root"
    assert_includes rake_task, "RecordingStudio::Engine.root"
    assert_includes rake_task, "tailwindcss:link_engine_sources"
  end

  def test_recording_studio_keeps_strict_recordable_declarations_enabled
    initializer_path = File.expand_path("dummy/config/initializers/recording_studio.rb", __dir__)
    initializer_source = File.read(initializer_path)

    assert_includes initializer_source, "config.require_recordable_declarations = true"
    assert_includes initializer_source, "config.authorize_write"
    assert_includes initializer_source, "root_recording.nil?"
    assert_includes initializer_source, "RecordingStudio.root_allowed?(recordable)"
    assert_includes initializer_source, "RecordingStudioAccessible.authorized?"
    assert_includes initializer_source, "AccessCreationContext.allowed?"
    refute_match(/authorize_write\s*=\s*->\(actor:, \*\*\) \{ actor\.present\? \}/, initializer_source)
    assert_includes initializer_source,
                    "config.recordable_types = [ \"Workspace\", \"Folder\", \"Page\", \"StudioBoard\" ]"
    refute_includes initializer_source, "config.include_children"
    refute_includes initializer_source, "config.features."
    refute_includes initializer_source, "v3"
  end

  def test_dummy_readme_explains_dummy_app_purpose
    readme_path = File.expand_path("dummy/README.md", __dir__)
    readme_source = File.read(readme_path)

    assert_includes readme_source, "This Rails app exists to validate the Recording Studio dashboard"
    assert_includes readme_source, "/recording_studio"
    assert_includes readme_source, "redirects to `/`"
    refute_includes readme_source, "flat_pack_sidebar"
  end

  def test_product_readme_is_the_template_guide
    readme = File.read(File.expand_path("../README.md", __dir__))

    assert_includes readme, "RecordingStudio"
    assert_includes readme, "dummy GitHub tag `v7.17.0`"
    refute_includes readme, "dummy GitHub tag `v7.8.0`"
    refute_includes readme, "dummy GitHub tag `v7.7.1`"
    refute_includes readme, "dummy GitHub tag `v7.4.0`"
    refute_includes readme, "dummy GitHub tag `v7.0.0`"
    refute_includes readme, "dummy GitHub tag `v6.10.0`"
    refute_includes readme, "dummy GitHub tag `v6.7.0`"
    refute_includes readme, "dummy GitHub tag `v6.3.0`"
    refute_includes readme, "dummy GitHub tag `v6.2.0`"
    refute_includes readme, "dummy GitHub tag `v4.7.0`"
    refute_includes readme, "dummy GitHub tag `v4.6.0`"
    refute_includes readme, "dummy GitHub tag `v4.5.0`"
    assert_includes readme, "dummy GitHub tag `v0.5.42`"
    refute_includes readme, "dummy GitHub tag `v0.2.0`"
    refute_includes readme, "dummy GitHub tag `v0.1.378`"
    refute_includes readme, "dummy GitHub tag `v0.1.377`"
    refute_includes readme, "dummy GitHub tag `v0.1.366`"
    refute_includes readme, "dummy GitHub tag `v0.1.356`"
    refute_includes readme, "dummy GitHub tag `v0.1.341`"
    refute_includes readme, "dummy GitHub tag `v0.1.331`"
    refute_includes readme, "dummy GitHub tag `v0.1.315`"
    assert_includes readme, "dummy GitHub tag `v0.70.0`"
    refute_includes readme, "dummy GitHub tag `v0.55.0`"
    refute_includes readme, "dummy GitHub tag `v0.54.0`"
    refute_includes readme, "dummy GitHub tag `v0.45.1`"
    refute_includes readme, "dummy GitHub tag `v0.43.1`"
    assert_includes readme, "dummy GitHub tag `v1.3.4`"
    refute_includes readme, "dummy GitHub tag `v1.2.3`"
    refute_includes readme, "dummy GitHub tag `v1.2.0`"
    refute_includes readme, "dummy GitHub tag `v1.0.0`"
    refute_includes readme, "dummy GitHub tag `v0.37.0`"
    refute_includes readme, "dummy GitHub tag `v0.14.1`"
    refute_includes readme, "dummy GitHub tag `v0.31.0`"
    refute_includes readme, "dummy GitHub tag `v0.14.0`"
    refute_includes readme, "dummy GitHub tag `v0.24.0`"
    refute_includes readme, "dummy GitHub tag `v0.12.2`"
    refute_includes readme, "dummy GitHub tag `v0.18.0`"
    refute_includes readme, "dummy GitHub tag `v0.17.0`"
    refute_includes readme, "dummy GitHub tag `v0.11.4`"
    refute_includes readme, "dummy GitHub tag `v0.10.1`"
    assert_includes readme, "dummy GitHub tag `v0.22.1`"
    refute_includes readme, "dummy GitHub tag `v0.16.1`"
    refute_includes readme, "dummy GitHub tag `v0.16.0`"
    refute_includes readme, "dummy GitHub tag `v0.15.1`"
    refute_includes readme, "dummy GitHub tag `v0.15.0`"
    assert_includes readme, "dummy GitHub tag `v0.11.1`"
    refute_includes readme, "dummy GitHub tag `v0.9.2`"
    refute_includes readme, "dummy GitHub tag `v0.9.1`"
    refute_includes readme, "dummy GitHub tag `v0.9.0`"
    refute_includes readme, "dummy GitHub tag `v0.8.0`"
    assert_includes readme, "dummy GitHub tag `v0.10.0`"
    refute_includes readme, "dummy GitHub tag `v0.7.1`"
    refute_includes readme, "dummy GitHub tag `v0.7.0`"
    refute_includes readme, "dummy GitHub tag `v0.6.3`"
    refute_includes readme, "dummy GitHub tag `v0.7.2`"
    refute_includes readme, "dummy GitHub tag `v0.6.2`"
    refute_includes readme, "dummy GitHub tag `v0.5.0`"
    refute_includes readme, "dummy GitHub tag `v0.5.1`"
    refute_includes readme, "dummy GitHub tag `v4.4.0`"
    refute_includes readme, "dummy GitHub tag `v4.3.0`"
    refute_includes readme, "dummy GitHub tag `v4.2.2`"
    refute_includes readme, "dummy GitHub tag `v4.2.1`"
    refute_includes readme, "dummy GitHub tag `v4.2.0`"
    refute_includes readme, "v0.1.177"
    refute_includes readme, "v0.1.133"
    refute_includes readme, "v3 declarations"
    refute_includes readme, "RecordingStudio v3"
    refute_includes readme, "ExampleService"
    refute_includes readme, "recording_studio/v3.0.0"
  end

  def test_dummy_widget_headings_use_flatpack_section_title
    widget_sources = %w[
      dummy/app/components/demo/overview_component.rb
      dummy/app/components/demo/checklist_component.rb
      dummy/app/components/demo/metric_component.rb
      dummy/app/components/demo/recent_items_component.rb
    ].map { |path| File.read(File.expand_path(path, __dir__)) }

    widget_sources.each do |source|
      assert_includes source, "FlatPack::SectionTitle::Component.new"
      assert_includes source, "size: :md"
      assert_includes source, "spacing: :none"
      assert_includes source, "level: :h3"
      refute_includes source, "tag.h3"
    end
  end

  def test_dummy_home_page_renders_a_registered_dashboard
    view_path = File.expand_path("dummy/app/views/dashboards/show.html.erb", __dir__)
    view_source = File.read(view_path)

    assert_includes view_source, "RecordingStudioDashboard.component"
    assert_includes view_source, "dummy_page_nav"
    refute_includes view_source, "FlatPack::Breadcrumb::Component"
    refute_includes view_source, 'title: "Demo"'
  end

  def test_dummy_docs_pages_use_minimal_flatpack_documentation_components
    docs_view_paths = Dir[File.expand_path("dummy/app/views/docs/*.html.erb", __dir__)].reject do |view_path|
      File.basename(view_path).start_with?("_")
    end
    refute_empty docs_view_paths

    docs_view_paths.each do |view_path|
      view_source = File.read(view_path)

      assert_includes view_source, "dummy_page_nav"
      assert_includes view_source, "FlatPack::PageTitle::Component"
      refute_includes view_source, "FlatPack::Card::Component"
      refute_includes view_source, "FlatPack::Breadcrumb::Component"
    end

    methods_view = File.read(File.expand_path("dummy/app/views/docs/methods.html.erb", __dir__))
    assert_includes methods_view, "FlatPack::SectionTitle::Component"
    assert_includes methods_view, "FlatPack::CodeBlock::Component"

    gem_views_view = File.read(File.expand_path("dummy/app/views/docs/gem_views.html.erb", __dir__))
    assert_includes gem_views_view, "FlatPack::Table::Component"
    refute_includes gem_views_view, "FlatPack::List::Component"

    recordable_types_view = File.read(File.expand_path("dummy/app/views/docs/recordable_types.html.erb", __dir__))
    assert_includes recordable_types_view, "FlatPack::List::Component"
    refute_includes recordable_types_view, "v3 parent/root"

    recordings_tree_view = File.read(File.expand_path("dummy/app/views/docs/recordings_tree.html.erb", __dir__))
    assert_includes recordings_tree_view, "FlatPack::Tree::Component"
    refute_includes recordings_tree_view, "Current structure"
    refute_includes recordings_tree_view, "This tree is generated from RecordingStudio::Recording records"
  end

  def test_dummy_recordings_tree_view_omits_structure_section_copy
    recordings_tree_view = File.read(File.expand_path("dummy/app/views/docs/recordings_tree.html.erb", __dir__))

    assert_includes recordings_tree_view, 'title: "Recordings tree"'
    assert_includes recordings_tree_view, "FlatPack::Tree::Component"
    recording_tree_partial = File.read(File.expand_path("dummy/app/views/docs/_recording_tree_node.html.erb", __dir__))
    assert_includes recording_tree_partial, "parent_builder.node"
    refute_includes recordings_tree_view, "Current structure"
    refute_includes recordings_tree_view, "This tree is generated from RecordingStudio::Recording records"
  end

  def test_engine_does_not_ship_a_home_view
    view_path = File.expand_path("../app/views/recording_studio_dashboard/home/index.html.erb", __dir__)

    refute File.exist?(view_path)
  end
end
