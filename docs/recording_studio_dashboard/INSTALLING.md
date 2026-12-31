> **Architecture Documentation**
> *   **Canonical Source:** [bowerbird-app/recording_studio_dashboard](https://github.com/bowerbird-app/RecordingStudio_dashboard/tree/main/docs/recording_studio_dashboard)
> *   **Last Updated:** December 9, 2026
>
> *Maintainers: Please update the date above when modifying this file.*

---

# Installing in a Host Application

This guide explains how to install the RecordingStudioDashboard engine in your Rails application.

---

## Prerequisites

- Rails 8.1+ application
- PostgreSQL (recommended for UUID compatibility)
- TailwindCSS (optional, for styling engine views)

---

## Installation Steps

### 1. Add the Gem

Add to your `Gemfile`:

```ruby
# From GitHub
gem "recording_studio_dashboard", github: "bowerbird-app/recording_studio_dashboard"

# Or from a local path (for development)
gem "recording_studio_dashboard", path: "../recording_studio_dashboard"

# Or from RubyGems (after publishing)
gem "recording_studio_dashboard"
```

### 2. Install Dependencies

```bash
bundle install
```

### 3. Run the Install Generator

```bash
rails generate recording_studio_dashboard:install
```

This will:
1. **Mount the engine** at `/recording_studio_dashboard` in your `config/routes.rb`. Lazy widget frames request this mount. Engine controllers inherit the host `ApplicationController`. Set `config.context_builder` in the initializer so those frames use the same context as the page. Set `config.parent_controller` only when that parent is a different controller.
2. **Create a configuration initializer** at `config/initializers/recording_studio_dashboard.rb`
3. **Optionally create `config/recording_studio_dashboard.yml`** for environment-specific settings
4. **Configure Tailwind** to include engine and FlatPack sources (if Tailwind is detected)
5. **Display post-installation instructions**

---

## What the Generator Does

### Routes

Adds this line to `config/routes.rb`:

```ruby
mount RecordingStudioDashboard::Engine, at: "/recording_studio_dashboard"
```

### Configuration

Creates `config/initializers/recording_studio_dashboard.rb`:

```ruby
# Register widgets and dashboards here. The gem registers none on install.
```

See [ARCHITECTURE.md](ARCHITECTURE.md) for registration and [CONFIGURATION.md](CONFIGURATION.md) for engine hooks.

### Tailwind CSS

If your app uses Tailwind, the generator adds `@source` directives to include engine views and FlatPack components:

```css
@source "../../vendor/bundle/**/recording_studio_dashboard/app/views/**/*.erb";
@source "../../vendor/bundle/**/flatpack/app/components/**/*.{rb,erb}";
```

This ensures Tailwind scans the engine's templates for class names during CSS compilation.

---

## Manual Installation

If you prefer not to use the generator:

### Mount the Engine

Add to `config/routes.rb`:

```ruby
Rails.application.routes.draw do
  mount RecordingStudioDashboard::Engine, at: "/recording_studio_dashboard"
  # ... your other routes
end
```

### Add Configuration (Optional)

Create `config/initializers/recording_studio_dashboard.rb`:

```ruby
RecordingStudioDashboard.register(:home) do
  row :main, title: "dashboards.home.overview" do
    widget :overview, span: 12
  end
end
```

Put the English in the host locale file. `title` is a translation key, not the words on the page.

```yaml
# config/locales/en.yml
en:
  dashboards:
    home:
      overview: "Overview"
```

### Configure Tailwind (If Using)

Add to your `app/assets/tailwind/application.css`:

```css
@source "../../vendor/bundle/**/recording_studio_dashboard/app/views/**/*.erb";
@source "../../vendor/bundle/**/flatpack/app/components/**/*.{rb,erb}";
```

Then rebuild:

```bash
bin/rails tailwindcss:build
```

---

## Verifying Installation

1. Start your Rails server:
   ```bash
   bin/rails server
   ```

2. Visit the mounted engine root:
   ```
   http://localhost:3000/recording_studio_dashboard
   ```

You should reach the mounted engine root route. In this template repository that route renders the engine home page; downstream addons may wire the mount path differently.

3. If the engine ships migrations, install and run them from the host app:
  ```bash
  rails generate recording_studio_dashboard:migrations
  bin/rails db:migrate
  ```

---

## Customizing the Mount Path

Change the mount path in `config/routes.rb`:

```ruby
# Mount at root
mount RecordingStudioDashboard::Engine, at: "/"

# Mount at a custom path
mount RecordingStudioDashboard::Engine, at: "/my-engine"

# Mount with constraints
mount RecordingStudioDashboard::Engine, at: "/recording_studio_dashboard", constraints: { subdomain: "api" }
```

---

## Accessing Engine Routes

From your host app views:

```erb
<%= link_to "Visit Engine", recording_studio_dashboard.root_path %>
```

From controllers:

```ruby
redirect_to recording_studio_dashboard.root_path
```

The `recording_studio_dashboard` helper provides access to all engine routes.

## RecordingStudio Host-App Check

This template's dummy app uses RecordingStudio `v7.17.0` (`>= 7.0`, `< 8.0` in the gemspec). Keep
`config.require_recordable_declarations = true`, declare every configured recordable with
`recording_studio_recordable(...)`, and create roots with `RecordingStudio.create_root_recording!(recordable, actor:)`.
`RecordingStudio.root_recording_for` only finds a root and returns `nil` when that recordable has none.
Child recordings must be created with an explicit `parent_recording`. Recording Studio `6.5` and newer
needs `config.authorize_write`. Core 7 authorizes a new root before the root row exists, so that write
has a nil `root_recording`. The dummy allows a persisted user to create a root recordable, and later
writes when the actor has an Accessible `:edit` grant on the root. Access-grant writes also allow
Accessible's access-creation context, or an `:admin` grant. Seeds bootstrap the owner before they record children.

When Accessible is bundled, the dummy pins Accessible `v0.70.0` and Trashable `v1.3.4`
with `require: false`. The dummy bundles Trashable directly. Accessible 0.70 does not require it. Root Switchable
`v0.22.1`, Metrics `v0.11.1`, and Cache `v0.10.0`. Run
`bin/rails generate recording_studio_accessible:migrations`,
migrate, and rebuild Tailwind after bumping FlatPack (`v0.5.42`). Hosts moving to Flatpack 0.2
remove the manual `flat_pack/heroicons` importmap pin and any `flat-pack--icon` controller registration.
Recording Studio
`6.9` stores `root_recording_id` on `recording_studio_events`. Copy core migration
`20261114090000_add_root_recording_id_to_recording_studio_events` before writing events.
Accessible `0.11.0+`
stores access roles as strings (`view` / `edit` / `admin`); hosts upgrading past that
release need the role-column migration. Accessible `0.14.0+` adds access constraint and
access rule tables for optional action audiences; English hosts need no copy changes for
the `0.15.0` i18n wave. Accessible `0.17.0` soft-trash filters use Trashable kept SQL
instead of `where(trashed_at: nil)`.

---

## Demo Surface

The engine does not ship a browser landing page. Use the dummy app home page as the template demo surface when you want a visible example of the addon experience.

If you want a branded landing page in a host app, create one in your application and route to it separately from the mounted engine.

---

## Troubleshooting

| Issue | Solution |
|-------|----------|
| Route not found | Ensure engine is mounted in `config/routes.rb`. |
| Styles missing | Run `bin/rails tailwindcss:build` after adding `@source`. |
| Generator fails | Check that the gem is installed: `bundle show recording_studio_dashboard`. |
| Configuration not applied | Ensure initializer runs after engine loads. |

---

## Uninstalling

1. Remove the mount line from `config/routes.rb`
2. Delete `config/initializers/recording_studio_dashboard.rb`
3. Remove the gem from `Gemfile`
4. Run `bundle install`
5. Remove the `@source` line from your Tailwind config

---

## Related Documentation

- [Configuration Guide](CONFIGURATION.md) – All configuration options
- [CSS and JS Assets Architecture](CSS_JS_ASSETS_ARCHITECTURE.md) – How Tailwind and asset scanning are wired

---

Happy integrating!
