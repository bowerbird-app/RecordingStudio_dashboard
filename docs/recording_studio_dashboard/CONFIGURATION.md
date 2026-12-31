# Configuration

`RecordingStudioDashboard::Configuration` stores a `RecordingStudio::Hooks` instance, a `layout` setting, and `widget_cache_expires_in`. It has no API key or feature flag. `merge!` calls a setter only when that setter exists, so unknown YAML keys are ignored.

`widget_cache_expires_in` is how long a cached widget fragment stays fresh. The default is 12 hours. A component can return another duration from `self.cache_expires_in(context, config)`. A nil return keeps this setting. Set the duration in the initializer when every cached widget should share a different lifetime. A blank setting falls back to 12 hours, so a fragment is never stored without an expiry.

`layout` defaults to `nil`. `RecordingStudio::Layout.accept` validates the value. Pass a layout name, `false`, or a callable that accepts `controller:`. Engine controllers call `recording_studio_layout { RecordingStudioDashboard.configuration.layout }`. A `nil` setting follows `RecordingStudio.configuration.layout`, then `recording_studio/default_layout`.

`to_h` returns the count of callbacks registered on each hook.

Lazy widget frames need a context, and they run inside the host controller.

`parent_controller` is the String class name engine controllers inherit. The default is `"::ApplicationController"`, the host controller. Set it in an initializer, before the engine controllers load, the same way Devise's `parent_controller` works. A host whose controller has another name sets `config.parent_controller = "::ThatController"`. The class must be an Action Controller. Passing a class, or setting the name after the engine controllers have loaded, does not change the inheritance until the next boot.

Host before_actions and helpers then run on `GET /recording_studio_dashboard/dashboards/:dashboard_id/widgets/:id`. `context_builder` receives that controller after those before_actions. The frame sets `Current.actor` only when the host has not set it.

`WidgetsController` keeps `layout false`. A layout on the parent, or `config.layout`, does not wrap the fragment.

When no actor is resolved, the frame returns 401 before the parent before_actions run. A parent that redirects anonymous visitors to sign-in does not replace the fragment. Once an actor is resolved, the parent filters still run and can halt the request. Permission and `visible_if` failures return 403. A missing placement returns 404. `prepare` does not run for those responses.

`context_builder` is a callable of `definition:`, `controller:`, and `actor:`. It returns the context the frame uses for `permission` and `visible_if`. The page and the frame must agree, or a person can request a widget the page hid. Read host state the parent before_actions already set, such as the current root when the host includes Root Switchable. This gem does not resolve a root itself.

`actor` is an optional callable of the controller. When it is unset, the frame uses the Warden user, then `RecordingStudio.configuration.actor`. The callable has to see the actor from the request. The 401 check runs before host before_actions. No actor means 401.

`definition_finder` is an optional callable of an id. Registered dashboards are found first. The finder loads a user-created definition, such as a saved board, when the id is not registered. Return nil when the id is unknown. The frame then responds 404.

Register dashboards in `config/initializers/recording_studio_dashboard.rb`. See `ARCHITECTURE.md`.

The engine loads `config/locales/en.yml` and appends that directory from the `recording_studio_dashboard.i18n` initializer. Gem sentences sit under `recording_studio_dashboard`. A host overrides those keys, and adds locales, in the host `config/locales` files. Row titles and the other registration strings are keys in the host locale, not sentences in the initializer.

The engine still loads host config in this order.

1. `Configuration#initialize`
2. `config/recording_studio_dashboard.yml`, when Rails can read it
3. `config.x.recording_studio_dashboard`
4. The host initializer, which runs as part of normal Rails boot and can call `configure`

The dummy app pins Recording Studio to GitHub tag `v7.17.0` and keeps `config.require_recordable_declarations = true`. `StudioBoard` declares `root: false` and `allowed_parent_types: ["Workspace"]`. Create a root with `RecordingStudio.create_root_recording!`. `root_recording_for` only finds an existing root.
