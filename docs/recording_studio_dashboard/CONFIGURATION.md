# Configuration

`RecordingStudioDashboard::Configuration` stores a `RecordingStudio::Hooks` instance and a `layout` setting. It has no API key, feature flag, or timeout setting. `merge!` calls a setter only when that setter exists, so unknown YAML keys are ignored.

`layout` defaults to `nil`. `RecordingStudio::Layout.accept` validates the value. Pass a layout name, `false`, or a callable that accepts `controller:`. Engine controllers call `recording_studio_layout { RecordingStudioDashboard.configuration.layout }`. A `nil` setting follows `RecordingStudio.configuration.layout`, then `recording_studio/default_layout`.

`to_h` returns the count of callbacks registered on each hook.

Lazy widget frames need three settings.

`context_builder` is a callable of `definition:`, `controller:`, and `actor:`. It returns the context the frame uses for `permission` and `visible_if`. The page and the frame must agree, or a person can request a widget the page hid.

`actor` is an optional callable of the controller. When it is unset, the frame uses the Warden user, then `RecordingStudio.configuration.actor`. No actor means 401.

`definition_finder` is an optional callable of an id. Registered dashboards are found first. The finder loads a user-created definition, such as a saved board, when the id is not registered. Return nil when the id is unknown. The frame then responds 404.

Register dashboards in `config/initializers/recording_studio_dashboard.rb`. See `ARCHITECTURE.md`.

The engine loads `config/locales/en.yml` and appends that directory from the `recording_studio_dashboard.i18n` initializer. Gem sentences sit under `recording_studio_dashboard`. A host overrides those keys, and adds locales, in the host `config/locales` files. Row titles and the other registration strings are keys in the host locale, not sentences in the initializer.

The engine still loads host config in this order.

1. `Configuration#initialize`
2. `config/recording_studio_dashboard.yml`, when Rails can read it
3. `config.x.recording_studio_dashboard`
4. The host initializer, which runs as part of normal Rails boot and can call `configure`

The dummy app pins Recording Studio to GitHub tag `v7.8.0` and keeps `config.require_recordable_declarations = true`. `StudioBoard` declares `root: false` and `allowed_parent_types: ["Workspace"]`. Create a root with `RecordingStudio.create_root_recording!`. `root_recording_for` only finds an existing root.
