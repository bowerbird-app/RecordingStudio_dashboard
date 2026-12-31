# Migration Notes

## Current Requirements

- Ruby 3.3 or newer
- Rails 8.1 or newer
- Recording Studio 7.0 or newer below 8.0 (`>= 7.0`, `< 8.0` in the gemspec; dummy GitHub tag `v7.17.0`, `~> 7.17`)
- Accessible dummy tag `v0.70.0` (`~> 0.70`), Trashable dummy tag `v1.3.4` (`~> 1.3`, `require: false`), Root Switchable dummy tag `v0.22.1` (`~> 0.22`), Metrics dummy tag `v0.11.1` (`~> 0.11`), and Cache dummy tag `v0.10.0` (`~> 0.10`)
- FlatPack `0.1.331` through `0.x` (`>= 0.1.331`, `< 1.0` in the gemspec; dummy GitHub tag `v0.5.42`, `~> 0.5`)

From `0.12.0`, the gemspec ranges stay the same. Development and dummy GitHub tags are Recording Studio `v7.17.0` (`~> 7.17`), Flatpack `v0.5.42` (`~> 0.5`), Accessible `v0.70.0` (`~> 0.70`), Trashable `v1.3.4` (`~> 1.3`), Root Switchable `v0.22.1` (`~> 0.22`), Metrics `v0.11.1` (`~> 0.11`), and Cache `v0.10.0` (`~> 0.10`). `view_component` stays `4.20.0`. Runtime dependencies of the published gem are unchanged. Hosts that vendor the dummy or development locks should rebuild Tailwind after the Flatpack bump. This dummy does not copy later Recording Studio core migrations. No migration from this gem and no install-generator rerun.

From `0.11.0`, a widget component may implement `self.placeholder(context, config)` and return a ViewComponent. The frame uses it for the lazy Turbo placeholder, `Preparation.loading`, and empty policy `:placeholder`. No method, or a nil return, keeps the default Flatpack rectangle skeleton. Keep `.placeholder` pure: it runs before `prepare` on a deferred widget, so a database query there defeats lazy loading. Existing widgets need no registration change. No migration and no install-generator rerun.

From `0.10.3`, row heading buttons and the view-more action use a medium Flatpack default button (`size: :md`) instead of small. Both share the same renderer. They stay outside `.fp-on-backdrop`. Development and dummy locks raise `action_text-trix` to `2.1.21` and `crass` to `1.0.10`. No migration and no install-generator rerun.

From `0.10.2`, cached widget fragments expire. The default is 12 hours (`config.widget_cache_expires_in`). `self.cache_expires_in(context, config)` on a component replaces that duration; nil keeps the engine default. Fragments written before this release have no expiry. Clear the fragment cache, or change `cache_key` once, after upgrading. No migration and no install-generator rerun.

From `0.10.1`, a deferred widget with empty policy `:hide` removes its grid cell when the frame loads empty. The response stays HTML and includes a turbo-stream `remove` for that cell. `:message`, `:placeholder`, and `:custom` keep the cell. A row with no cells left is removed with its heading. The engine pins `controllers/recording_studio_dashboard/row_controller` and serves it from `app/javascript`. A host that already lazy-loads Stimulus controllers from the `controllers` prefix gets that file with no registration change and no install-generator rerun. `collapse: :expand` still assigns spans when the row is composed, and does not widen the remaining cards after the frame loads. A blank cached fragment for an inline `:hide` widget is ignored. No migration.

From `0.10.0`, engine controllers inherit `config.parent_controller` (`"::ApplicationController"` by default). Lazy widget frames run that controller's before_actions and helpers, and `context_builder` receives the controller after those filters. A frame with no actor still returns 401 before the filters. `layout false` stays on the widget frame. No migration and no install-generator rerun. Hosts whose controller is not `::ApplicationController` set `config.parent_controller` to that class name in an initializer. Hosts can drop a `context_builder` root lookup that only existed because the frame skipped host setup, and can drop `RecordingStudioDashboard::ApplicationController.helper` when that module is already on the parent controller. `context_builder` stays required.

From `0.8.0`, row titles, descriptions, action labels, button labels, empty-state messages, widget titles, widget descriptions, widget `empty_message`, and `Preparation.empty(message:)` are translation keys. Pass a Symbol (`:"dashboards.home.title"`) or a dotted String (`"dashboards.home.title"`). A sentence raises `ArgumentError` at registration. Add the copy to the host `config/locales`. The gem's own English lives under `recording_studio_dashboard` in the engine locale file. Override those keys in the host locale to change "Nothing in this section", "Nothing to show yet", and "This widget could not be displayed." No migration and no install-generator rerun.

Dashboard headers and section titles use Flatpack `.fp-on-backdrop`, which ships in `0.1.327`. Row actions and heading buttons are default buttons and stay outside that class. A registered row action shows only when a widget `prepare` returns `Preparation.content(..., truncated: true)`. Heading `buttons:` show even when that action is hidden. Reload Flatpack CSS after the bump. Do not rebuild Tailwind for this class. Do not rerun the install generator.

From `0.3.0`, integer spans 4-6 are full width on phones. Existing `span: 6` placements do not need a registration change. Pass a span hash only when a placement must keep a different phone width.

From `0.4.0`, a row may set `buttons:` to a list of `{ label, url }` hashes. Optional keys are `icon`, `method`, and `visible_if`. Existing rows do not need a registration change.

From `0.5.0`, pin `recording_studio_dashboard` to `0.5.0` or newer below the next breaking release. The gemspec allows Flatpack `>= 0.1.331`, `< 1.0` and Recording Studio `>= 7.0`, `< 8.0`. Create a root with `RecordingStudio.create_root_recording!(recordable, actor:)`. `root_recording_for` only finds one.

From `0.5.1`, the gemspec ranges stay the same. Development and dummy GitHub tags are Recording Studio `v7.4.0`, Flatpack `v0.1.377`, Accessible `v0.45.1`, Trashable `v1.0.0`, Root Switchable `v0.16.0`, Metrics `v0.9.0`, and Cache `v0.7.0`. Recording Studio `7.4.0` adds the index migration `20261116230000_add_recording_studio_recordings_root_type_creation_index` (`index_rs_recordings_on_root_type_created_at_id`). Hosts on `7.4.0` install and run core's migrations with `bin/rails recording_studio:install:migrations && bin/rails db:migrate`.

From `0.5.2`, the gemspec ranges stay the same. Development and dummy GitHub tags are Recording Studio `v7.7.1`, Flatpack `v0.1.378`, Accessible `v0.54.0`, Trashable `v1.2.0`, Root Switchable `v0.16.0`, Metrics `v0.9.1`, and Cache `v0.7.0`. This dummy does not copy the Recording Studio `7.4`, `7.5`, or `7.7` core migrations. Hosts install and run core's migrations with `bin/rails recording_studio:install:migrations && bin/rails db:migrate`.

From `0.7.0`, a row may set `title_size:` to `:lg`, `:md`, or `:sm`. The default stays `:lg`. `row_title_size` in the definition block, or `row_title_size` on a layout hash, sets that default for rows that omit `title_size`. A row `description` renders as the section title subtitle when the row has a title. No migration and no install-generator rerun.

From `0.6.0`, the gemspec ranges stay the same. Development and dummy GitHub tags are Recording Studio `v7.8.0` (`~> 7.8`), Flatpack `v0.2.0` (`~> 0.2`), Accessible `v0.55.0` (`~> 0.55`), Trashable `v1.2.3` (`~> 1.2`), Root Switchable `v0.16.1` (`~> 0.16`), Metrics `v0.9.2` (`~> 0.9`), and Cache `v0.7.1` (`~> 0.7`). `view_component` stays `4.20.0`. Hosts MUST run the Recording Studio 7.4, 7.5 and 7.7 migrations if they have not. This dummy does not copy those core migrations. flat_pack 0.2.0 is supported; hosts moving to 0.2 must remove the manual `flat_pack/heroicons` importmap pin and any `flat-pack--icon` controller registration. The dummy Tailwind `@source` stays the engine symlink `vendor/engines/flat_pack/app/components`. That link follows the installed revision, so the CSS path does not embed a git hash. Do not rerun `flat_pack:install`.

Recording Studio `6.5` and newer refuses a write until `config.authorize_write` is set. The dummy policy allows an edit grant on the root, and an admin grant (or Accessible's access-creation context) when the recordable is an access grant. Seeds call `bootstrap_owner_access!` before child recordings. The mounted root switcher also requires an Accessible `:view` grant on the current root. Trashable `0.14.0` adds `purge_at` on `recording_studio_recordings`. Recording Studio `6.9` requires `root_recording_id` on `recording_studio_events`. The dummy copies `20261114090000_add_root_recording_id_to_recording_studio_events`. Run the dummy migrations after the pin bump.
- Public RubyGems and GitHub access for dependency installation

## Verification

Install both bundles and run the complete gem and dummy app test path:

```bash
bundle install
BUNDLE_GEMFILE=test/dummy/Gemfile bundle install
bundle exec rake test:all
```

Run the dummy app from its directory for browser verification:

```bash
cd test/dummy
bin/dev
```

Use the [FlatPack repository](https://github.com/bowerbird-app/flatpack) and the live FlatPack demo linked from the top-level README for current component documentation.
