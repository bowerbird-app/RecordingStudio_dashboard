# Changelog

## [0.12.0] - 2026-12-31

### Changed

- Development and dummy Gemfiles pin the latest GitHub release tags: Recording Studio `v7.17.0` (`~> 7.17`), Flatpack `v0.5.42` (`~> 0.5`), Accessible `v0.70.0` (`~> 0.70`), Trashable `v1.3.4` (`~> 1.3`, `require: false`), Root Switchable `v0.22.1` (`~> 0.22`), Metrics `v0.11.1` (`~> 0.11`), and Cache `v0.10.0` (`~> 0.10`).
- Gemspec ranges stay `recording_studio` `>= 7.0`, `< 8.0` and `flat_pack` `>= 0.1.331`, `< 1.0`. `rails` stays `~> 8.1.0`. `view_component` stays `4.20.0`. Runtime dependencies of the published gem are unchanged; the pin moves are development and dummy (dev/test) dependencies.

### Upgrade

- Pin `recording_studio_dashboard` to `0.12.0`. Hosts on `0.11.0` keep the same gemspec ranges. No migration from this gem and no install-generator rerun.
- Dummy and development GitHub tags move to the list above. Hosts that install Recording Studio themselves still run `bin/rails recording_studio:install:migrations && bin/rails db:migrate`. This dummy does not copy those core migrations.
- Hosts moving dummy or development pins to Flatpack `0.5` should rebuild Tailwind after the bump. Dummy heading-button tests follow Flatpack `0.5` medium control padding tokens (`--control-padding-x-md` / `--control-padding-y-md`).

### Security

- Security: lockfile-only dependency updates (nokogiri `1.19.7` → `1.20.0`, rdoc `8.1.0` → `8.2.0`, simplecov `1.3.2` → `1.3.3`, bootsnap `1.26.0` → `1.27.1`, kamal `2.12.0` → `2.13.0`).

## [0.11.0] - 2026-12-21

### Added

- A widget component may implement `self.placeholder(context, config)` and return a ViewComponent. The frame uses that component in the lazy Turbo placeholder, when `prepare` returns `Preparation.loading`, and when empty policy `:placeholder` keeps the column. No method, or a nil return, keeps the default Flatpack rectangle skeleton. Keep `.placeholder` pure: it runs on the first paint of a deferred widget, before `prepare`, so a database query there defeats lazy loading.

### Upgrade

- Pin `recording_studio_dashboard` to `0.11.0`. No migration and no install-generator rerun.
- Existing widgets keep the rectangle skeleton. Add `self.placeholder(context, config)` only on a widget that should draw its own loading shape. Return a component, or nil to keep the default. Do not query the database from `.placeholder`.

## [0.10.3] - 2026-12-20

### Changed

- Row heading buttons and the view-more action use a medium Flatpack default button (`style: :default`, `size: :md`) instead of small. Both share the same renderer, so `buttons:` and the action change together. They stay outside `.fp-on-backdrop` so the filled pill keeps dark type.
- Development and dummy locks raise `action_text-trix` to `2.1.21` and `crass` to `1.0.10` so `bundler-audit` stays clear.

### Upgrade

- Pin `recording_studio_dashboard` to `0.10.3`. No migration and no install-generator rerun.
- Hosts pick up the medium heading buttons after the pin. Registration, copy keys, and the truncated view-more rule stay the same.
- Hosts that vendor these lockfiles pick up `action_text-trix` `>= 2.1.20` and `crass` `>= 1.0.10`.

## [0.10.2] - 2026-12-14

### Changed

- Cached widget fragments expire. The default is 12 hours, `config.widget_cache_expires_in`. A component can return a shorter duration from `self.cache_expires_in(context, config)`. A nil return keeps the engine default. Every fragment write passes `expires_in`, so a cache entry cannot stay forever.

### Upgrade

- Pin `recording_studio_dashboard` to `0.10.2`. No migration and no install-generator rerun.
- Fragments written before this release have no expiry. Clear the fragment cache, or change `cache_key` once, after upgrading. Otherwise a host can keep serving HTML whose signed file URLs have already expired.
- Leave `config.widget_cache_expires_in` unset to keep 12 hours. Set it in `config/initializers/recording_studio_dashboard.rb` when every cached widget should use another duration. Add `self.cache_expires_in(context, config)` only on a widget that must expire sooner.

## [0.10.1] - 2026-12-10

### Changed

- A deferred widget with empty policy `:hide` removes its grid cell when the frame loads empty. The response stays HTML and includes `<turbo-stream action="remove">` for that cell. `:message`, `:placeholder`, and `:custom` keep the cell.
- Each grid cell has a stable DOM id. A Stimulus controller on a row that contains a deferred `:hide` widget removes the row, heading included, when the last cell leaves.
- `collapse: :expand` still assigns spans when the row is composed. It does not widen the cards that remain after a deferred `:hide` frame loads.
- A blank cached fragment for an inline `:hide` widget is not reused.

### Upgrade

- Pin `recording_studio_dashboard` to `0.10.1`. No migration and no install-generator rerun.
- Hosts that already lazy-load Stimulus controllers from the `controllers` prefix pick up `controllers/recording_studio_dashboard/row_controller` from the engine importmap.
- A host that does not load that controller still drops the empty cell. The row heading stays until the controller is loaded.
- Change `cache_key` only if a widget cached a non-blank empty `:hide` body. A blank fragment is already ignored.

## [0.10.0] - 2026-12-09

### Changed

- Engine controllers inherit `config.parent_controller`. The default is `"::ApplicationController"`, the host controller. Set a String class name in an initializer, before the engine controllers load, the same way Devise's `parent_controller` works.
- Lazy widget frames run that parent's before_actions and helpers. `config.context_builder` is still required. It receives the controller after those before_actions.
- A frame with no resolved actor returns 401 before the parent before_actions, so a sign-in redirect does not replace the fragment. Permission and `visible_if` failures stay 403. A missing placement stays 404. `prepare` does not run for those responses.
- `WidgetsController` keeps `layout false`. The fragment stays unwrapped when the parent or `config.layout` names a layout.
- The frame sets `Current.actor` only when the host has not already set it.

### Upgrade

- Pin `recording_studio_dashboard` to `0.10.0`. No migration and no install-generator rerun.
- Hosts on `::ApplicationController` leave `parent_controller` unset.
- A host whose controller has another name adds `config.parent_controller = "::ThatController"` to `config/initializers/recording_studio_dashboard.rb`.
- Keep `config.context_builder`. It can read host state the parent before_actions already set, including the current root when the host includes Root Switchable. Remove a root lookup inside `context_builder` that only existed because the frame skipped that before_action. Remove `RecordingStudioDashboard::ApplicationController.helper SomeEngine.helpers` when that module is already included by the parent controller.
- The mounted engine root uses the same parent filters. A parent that requires a signed-in user applies that requirement to `GET /recording_studio_dashboard`. Widget frames still answer 401 when no actor is resolved.

## [0.9.0] - 2026-12-08

### Changed

- `DashboardComponent` no longer composes or prepares widgets in `initialize`. Composition runs in `before_render`.
- The first visible row is eager. Later rows render a lazy Turbo frame and are prepared only when that frame is requested. Set `loading: :eager` on a placement or widget type to keep a later widget on the first paint. Set `loading: :lazy` to defer a first-row widget.
- The engine route `GET /recording_studio_dashboard/dashboards/:dashboard_id/widgets/:id` prepares and renders that placement. It returns 401 without an actor, 403 when `permission` or `visible_if` fails, and 404 when the placement is missing. `prepare` does not run for those responses. The host page must load Turbo so the frame requests that route.
- A component may implement `self.cache_key(context, config)`. The fragment key is that version plus the placement, the actor, and the root (`root_recording` or `root` on the context). No method, or a nil return, means no cache. A cache hit does not call `prepare` again.
- A deferred widget keeps a registered row action on the first response. Use `loading: :eager` when the action should wait for `truncated: true`. A deferred `:hide` empty widget keeps its column until the frame returns empty.

### Upgrade

- Pin `recording_studio_dashboard` to `0.9.0`. Mount the engine if it is not mounted yet. The install generator already adds `mount RecordingStudioDashboard::Engine`.
- Set `config.context_builder` to the same context the page passes to `component` / `present`. Pass `actor:` as you already do for preferences, so cached fragments stay per person.
- Hosts that need a below-the-fold widget in the first response set `loading: :eager`. Hosts that need the first row deferred set `loading: :lazy`.
- Add `self.cache_key(context, config)` only on widgets whose output should be fragment cached. Include the workspace in that version when the context does not expose `root_recording` or `root`.
- No migration and no install-generator rerun.
- Development and dummy Gemfiles pin `rack` to `~> 3.2, >= 3.2.9` and `websocket-driver` to `~> 0.9, >= 0.9.2` so `bundler-audit` stays clear. Hosts that vendor these lockfiles pick up the same floors.

## [0.8.0] - 2026-12-01

### Changed

- Visitor copy is an I18n key. Row `title`, `description`, action `label`, button `label`, and empty-state `message` accept a Symbol or a dotted String. Widget `title`, `description`, `empty_message`, and `Preparation.empty(message:)` use the same contract. Plain sentences raise `ArgumentError` when the dashboard or widget is defined.
- The key is stored and translated with `I18n.t` when the dashboard renders, so it follows the request locale. A missing key raises in development and test.
- The engine ships `config/locales/en.yml` under `recording_studio_dashboard` for the empty-row, empty-widget, and widget-error sentences. Hosts override those keys and add locales in their own locale files.

### Upgrade

- Pin `recording_studio_dashboard` to `0.8.0`. Replace every registered sentence with a translation key and add the English (and any other locale) in the host app. `config/locales/en.yml` in the host overrides `recording_studio_dashboard.rows.empty`, `recording_studio_dashboard.widgets.empty`, and `recording_studio_dashboard.widgets.error` when the gem wording should change. No migration and no install-generator rerun. There is no compatibility path for literal strings.

## [0.7.0] - 2026-12-01

### Added

- A row accepts `title_size:` (`:lg`, `:md`, or `:sm`). The default is `:lg`. Call `row_title_size` in the dashboard block before the rows that should inherit another size. A layout hash uses `row_title_size` on the layout and `title_size` on a row. `definition_from_layout` reads both. An unknown size raises `ArgumentError` when the dashboard is defined.
- A row `description` renders as the Flatpack section title subtitle when the row has a title. A description with no title stays off the heading.

### Upgrade

- Pin `recording_studio_dashboard` to `0.7.0`. Rows that omit `title_size` stay `:lg`. A stored `description` now shows under the row title. No migration and no install-generator rerun.

## [0.6.0] - 2026-11-19

### Changed

- Development and dummy Gemfiles pin the latest GitHub release tags: Recording Studio `v7.8.0` (`~> 7.8`), Flatpack `v0.2.0` (`~> 0.2`), Accessible `v0.55.0` (`~> 0.55`), Trashable `v1.2.3` (`~> 1.2`, `require: false`), Root Switchable `v0.16.1` (`~> 0.16`), Metrics `v0.9.2` (`~> 0.9`), and Cache `v0.7.1` (`~> 0.7`).
- Gemspec ranges stay `recording_studio` `>= 7.0`, `< 8.0` and `flat_pack` `>= 0.1.331`, `< 1.0`. `rails` stays `~> 8.1.0`. `view_component` stays `4.20.0`.
- The dummy drops the manual `flat_pack/heroicons` importmap pin. The captured install page drops that pin and the `flat-pack--icon` controller. Heading-button tests assert the rendered plus icon SVG.
- Dummy dashboard tests follow Recording Studio 7.8's backdrop image: `decoding="async"` and `fetchpriority="low"`, with no `loading` attribute.

### Upgrade

- Pin `recording_studio_dashboard` to `0.6.0`. Hosts on `0.5.2` keep the same gemspec ranges. Hosts still on Flatpack `0.1.x` can resolve. No migration from this gem and no install-generator rerun.
- Hosts MUST run the Recording Studio 7.4, 7.5 and 7.7 migrations if they have not. This dummy does not copy those core migrations.
- flat_pack 0.2.0 is supported; hosts moving to 0.2 must remove the manual `flat_pack/heroicons` importmap pin and any `flat-pack--icon` controller registration.
- Compare [v0.5.2...v0.6.0](https://github.com/bowerbird-app/RecordingStudio_dashboard/compare/v0.5.2...v0.6.0).

## [0.5.2] - 2026-11-18

### Changed

- Development and dummy Gemfiles pin the latest GitHub release tags: Recording Studio `v7.7.1`, Flatpack `v0.1.378`, Accessible `v0.54.0`, Trashable `v1.2.0` (`require: false`), Root Switchable `v0.16.0`, Metrics `v0.9.1`, and Cache `v0.7.0`.
- Gemspec ranges stay `recording_studio` `>= 7.0`, `< 8.0` and `flat_pack` `>= 0.1.331`, `< 1.0`. `rails` stays `~> 8.1.0`.

### Upgrade

- Pin `recording_studio_dashboard` to `0.5.2`. Hosts on `0.5.1` keep the same gemspec ranges. No migration and no install-generator rerun.
- Dummy and development GitHub tags move to the list above. Hosts that install Recording Studio themselves still run `bin/rails recording_studio:install:migrations && bin/rails db:migrate`. This dummy does not copy the Recording Studio `7.4`, `7.5`, or `7.7` core migrations.

## [0.5.1] - 2026-11-16

### Changed

- Development and dummy Gemfiles pin the latest GitHub release tags: Recording Studio `v7.4.0`, Flatpack `v0.1.377`, Accessible `v0.45.1`, Trashable `v1.0.0` (`require: false`), Root Switchable `v0.16.0`, Metrics `v0.9.0`, and Cache `v0.7.0`.
- Gemspec ranges stay `recording_studio` `>= 7.0`, `< 8.0` and `flat_pack` `>= 0.1.331`, `< 1.0`. `rails` stays `~> 8.1.0`.
- Root and dummy lockfiles move `puma` from `8.0.2` to `8.1.1`. `8.0.2` is covered by the Puma advisories fixed in `8.0.3`.

### Upgrade

- Pin `recording_studio_dashboard` to `0.5.1`. Hosts on `0.5.0` keep the same gemspec ranges. No migration and no install-generator rerun.
- Dummy and development GitHub tags move to the list above. Trashable `1.0.0` drops its own hook registry. This gem does not call that registry.
- `puma` is the dummy server, not a runtime dependency. A host that vendors these lockfiles gets `8.1.1`.

## [0.5.0] - 2026-11-15

### Changed

- `recording_studio` is `>= 7.0`, `< 8.0`. Development and dummy Gemfiles pin GitHub tag `v7.0.0`.
- Dummy addon pins that accept core 7 stay in place: Accessible `v0.43.1`, Trashable `v0.16.1` (`require: false`), Root Switchable `v0.15.1`. Metrics stays `v0.8.0`. Cache stays `v0.6.3`. Flatpack stays `v0.1.366`.
- `flat_pack` stays `>= 0.1.331`, `< 1.0`. `rails` stays `~> 8.1.0`. No dependency uses a `~> 0.x.y` cap.
- Seeds, docs tests, declaration tests, and the root switch test create roots with `RecordingStudio.create_root_recording!`. `root_recording_for` only finds a root and returns `nil` when there is none.
- The dummy `authorize_write` policy allows a persisted user to create a root recordable. Later writes still need an Accessible grant.
- Seeds look up an existing child with `Recording.kept`.
- Dummy lock updates `msgpack` to `1.8.7` (CVE-2026-126366).

### Upgrade

- Pin `recording_studio_dashboard` to `0.5.0` and Recording Studio to `7.0` or newer below `8.0`. Hosts still on `6.x` cannot resolve this release.
- Replace `root_recording_for` calls that created a root with `create_root_recording!(recordable, actor:)`. Keep `root_recording_for` for lookup and handle `nil`.
- Allow `authorize_write` when `root_recording` is nil and the recordable is a root type. Core 7 authorizes that write before the root row exists.
- When Accessible is bundled, use a release that accepts Recording Studio 7. The dummy pins Accessible `v0.43.1`, Trashable `v0.16.1`, and Root Switchable `v0.15.1`.
- Do not rerun the install generator. This release adds no migration.

## [0.4.2] - 2026-11-15

### Changed

- Allow recording_studio < 8.0 (core 7 phase 1).

### Upgrade

- Pin `recording_studio_dashboard` to `0.4.2`. Hosts on Recording Studio `6.2` through `7.x` can resolve. Dummy GitHub tags stay on core `6.x`. Do not rerun the install generator.

## [0.4.1] - 2026-11-13

### Changed

- `flat_pack` is `>= 0.1.331`, `< 1.0`. Later `0.x` releases can resolve. The floor stays `0.1.331`.
- `recording_studio` is `~> 6.0`, `>= 6.2`. The 6.2 floor stays. The upper bound stays below `7.0`.

### Upgrade

- Pin `recording_studio_dashboard` to `0.4.1`. Hosts on Recording Studio `6.2` or newer in `6.x`, and Flatpack `0.1.331` through `0.x`, can resolve. Dummy GitHub tags stay `v6.3.0` and `v0.1.341`. Do not rerun the install generator.

## [0.4.0] - 2026-11-11

### Added

- A row accepts `buttons:`, a list of heading buttons. Each button needs `label` and `url`. Optional keys are `icon`, `method` (`:get`, `:post`, `:put`, `:patch`, or `:delete`), and `visible_if`. The buttons render in declared order, immediately left of the view-more action. They show when no widget is truncated. A false `visible_if` hides that button. The same list is accepted from the Ruby DSL and from `definition_from_layout` string keys.

### Upgrade

- Pin `recording_studio_dashboard` to `0.4.0`. Existing rows stay the same until a host adds `buttons:`. Do not rerun the install generator.

## [0.3.0] - 2026-11-11

### Changed

- The gem version is `0.3.0`.
- Integer spans 4, 5, and 6 use `base: 2` on the 12-column map, so they fill the row on phones. Spans 1-3 stay two-up at base. Spans 7-12 are unchanged.
- A placement may set `span:` to a Flatpack Grid breakpoint hash such as `{ base: 2, lg: 6 }`. Valid hashes go straight to `grid.with_item(span:)`. Integers still go through `WidgetFrameComponent.item_span`. Collapse `:expand` / `:preserve` and `data-dashboard-span` use the `:lg` value, or the largest value when `:lg` is missing. `:expand` that actually redistributes leftover columns replaces a hash with an integer.

### Upgrade

- Pin `recording_studio_dashboard` to `0.3.0`. Integer placements of span 4, 5, or 6 become full width on phones. No widget registration change is required. A host that needs a half-width phone cell can pass a hash such as `span: { base: 1, md: 2, lg: 6 }`. Do not rerun the install generator.

## [0.2.1] - 2026-11-04

### Changed

- The gem version is `0.2.1`.
- Engine controllers call `recording_studio_layout { RecordingStudioDashboard.configuration.layout }`. `RecordingStudioDashboard::Configuration#layout` defaults to `nil` and is validated by `RecordingStudio::Layout.accept`. A `nil` setting follows `RecordingStudio.configuration.layout`, then `recording_studio/default_layout`.
- Development and dummy locks pin Recording Studio `v6.3.0`, Flatpack `v0.1.341`, Accessible `v0.24.0`, Trashable `v0.12.2`, Root Switchable `v0.11.4`, Metrics `v0.7.2`, and Cache `v0.6.2`. The gemspec floor stays `recording_studio` `~> 6.2` and Flatpack `>= 0.1.331`, `< 0.2`.
- `rack` is `>= 3.2.8` in both lockfiles. `view_component` stays `4.20.0`.
- The dummy no longer prepends a Flatpack Card and PageNav keyword shim.

### Upgrade

- Pin `recording_studio_dashboard` to `0.2.1`, Flatpack to `v0.1.341`, and Recording Studio to `v6.3.0`. Raise `rack` to `3.2.8` or newer. Keep `view_component` at `4.20.0`. Reload the host. No Featured In registration change. Do not rerun the install generator.

## [0.2.0] - 2026-10-30

### Changed

- The gem version is `0.2.0`.
- Runtime Flatpack floor is `>= 0.1.331`, `< 0.2`. Development and dummy locks use GitHub tag `v0.1.331`.
- Dashboard rows pass each widget through Flatpack Grid `with_item` with a responsive `span:` hash. The proportional 12-column map stays in Dashboard. Widget frames render only their body. Grid cells get `fp-grid__item` plus the same `col-span-*` classes as before.

### Upgrade

- Pin `recording_studio_dashboard` to `0.2.0` and Flatpack to `v0.1.331`.
- Reload Flatpack CSS. Rebuild host Tailwind so `col-span-1` through `col-span-12`, `col-span-full`, the `sm:` / `md:` / `lg:` / `xl:` prefixes, `fp-grid__item`, and `gap-[var(--stack-gap-sm)]` / `gap-[var(--stack-gap-md)]` / `gap-[var(--stack-gap-lg)]` exist. Flatpack Grid gap now uses those stack tokens instead of `gap-2` / `gap-4` / `gap-6`. Do not rerun the install generator. No Featured In registration change.

## [0.1.2] - 2026-10-29

### Changed

- The gem version is `0.1.2`.
- Dummy coverage reports are gitignored and untracked. They stay generated artifacts.
- Dummy PostgreSQL fallback names are `recording_studio_dashboard_development` and `recording_studio_dashboard_test`.

### Upgrade

- Pin `recording_studio_dashboard` to `0.1.2`. Reload the host. No Featured In code change.

## [0.1.1] - 2026-10-28

### Changed

- Dummy overview, checklist, metric, and recent-item widgets use Flatpack `SectionTitle` for card and carousel headings.
- Row heading actions use a Flatpack default button (`style: :default`, `size: :sm`) instead of ghost. The action stays outside `.fp-on-backdrop` so the filled pill keeps dark type. Hosts see this after they pin this revision. No Featured In change is required.
- The dashboard column uses `gap-12` between the header and rows so sections sit farther apart. The gap inside a row stays `gap-3`.
- A row heading action renders only when a widget `prepare` returns `Preparation.content(..., truncated: true)`. Empty and short lists keep the title and hide View all. Hosts pass that flag from `prepare`. No Featured In registration change in this gem.

### Upgrade

- Pin `recording_studio_dashboard` to `0.1.1`. Reload the host. No Featured In code change.
- If a host registers a row `action:`, return `truncated: true` from that row's widget `prepare` when the shown list is shorter than the full set. Otherwise the heading action stays hidden.

## [0.1.0] - 2026-10-27

### Added

- Dashboard, row, and widget registration. Definitions stay in Ruby.
- A 12-column layout with `:expand` and `:preserve` when a placement is hidden.
- Permission checks before widget `prepare`, plus visibility predicates and empty policies `:hide`, `:message`, `:placeholder`, and `:custom`.
- Fixed dashboards, personalised override rows, and `definition_from_layout` for user-created boards.
- Dummy dashboards for a greeting header, a mixed row, a collection widget in grid and carousel, metric widgets, empty rows, and a personalised hide.

### Changed

- The gem name is `recording_studio_dashboard` at version `0.1.0`.
- Runtime dependencies are `rails`, `recording_studio` `~> 6.2`, and `flat_pack` `>= 0.1.327`, `< 0.2`.
- The dummy app uses Recording Studio `v6.2.0` and fills the default layout background image slot.
- Development and dummy locks use Flatpack `v0.1.327` so `view_component` is `4.20.0`. `crass` is `1.0.8` and `net-ssh` is `7.3.8`.
- Dashboard headers and section titles use `.fp-on-backdrop`. Page text follows a layout photo. The widget grid does not, so cards keep their own text. Reload Flatpack CSS. Do not rebuild Tailwind for this class.
- The dummy top nav uses default buttons and stays outside `.fp-on-backdrop`. That class sets page text to the photo color. It does not retarget `--button-default-text-color`, and the default fill stays light, so those buttons stay dark on a light pill.
