# Recording Studio Dashboard

Recording Studio Dashboard composes dashboards for Recording Studio applications. A host registers dashboards, rows, and widgets in Ruby. The gem places each widget on a 12-column grid. The widget renders everything inside its area.

The dummy app demonstrates the framework with generic studio widgets. Featured In can register its own widgets the same way. This gem does not depend on press kits, messages, or any other domain gem.

## Hierarchy

```text
Dashboard
  ├── Header
  ├── Row
  │     ├── Widget
  │     │     └── Widget-owned content
  │     └── Widget
  │           └── Widget-owned content
  └── Row
        └── Widget
              ├── Content item
              ├── Content item
              └── Content item
```

A widget is one dashboard unit. Cards, checklist steps, carousel slides, and metric figures inside that unit belong to the widget's component. The dashboard counts placements, not the items a widget draws.

## Register a dashboard

Definitions live in Ruby. They are not database records.

```ruby
RecordingStudioDashboard.register(:home) do
  header component: WelcomeComponent

  row :press_center, title: "dashboards.home.press_center" do
    widget :press_center_overview, span: 6
    widget :getting_started, span: 6
  end

  row :activity, title: "dashboards.home.activity",
      action: { label: "dashboards.home.view_all", url: "/kits" } do
    widget :recent_press_kits, span: 12, config: { limit: 10, display: :carousel }
  end

  row :stats, title: "dashboards.home.stats" do
    widget :downloads, span: 6
    widget :views, span: 6
  end
end
```

`RecordingStudioDashboard.component(:home, context: context)` returns the dashboard component. Render it from a host view. The header component receives `context:`. Site logo, account menu, and top navigation stay in the host layout.

A row heading is a Flatpack section title, any visible `buttons:`, and an optional action. `title_size:` is `:lg`, `:md`, or `:sm`. Omitted sizes stay `:lg`. Call `row_title_size` in the dashboard block before the rows that should inherit another size. A layout hash uses `row_title_size` on the layout and `title_size` on a row. An unknown size raises `ArgumentError` when the dashboard is defined. `description` renders as the section title subtitle when the row has a title. A description with no title is left off the heading. Each button and the action are medium Flatpack default buttons. Keep that group outside `.fp-on-backdrop` so the filled pills keep dark type. The dashboard stack uses `gap-12` between rows. The gap from a row title to its widgets stays small. Registering an `action:` is not enough. The composer keeps that button when an eager widget returns `truncated: true` from `prepare`, or when the row still has a deferred widget. Heading buttons render in declared order, then the action. They stay on the heading when the list is not truncated. A button `visible_if` uses the same symbol or callable as a row. False hides that button only.

```ruby
RecordingStudioDashboard.register(:home) do
  row_title_size :md

  row :activity, title: "dashboards.home.activity",
      action: { label: "dashboards.home.view_all", url: "/kits" },
      buttons: [{ label: "dashboards.home.new", url: "/kits/new", icon: "plus", method: :post, visible_if: :can_add? }] do
    widget :recent_press_kits, span: 12, config: { limit: 10, display: :carousel }
  end

  row :stats, title: "dashboards.home.stats", title_size: :sm,
      description: "dashboards.home.stats_description" do
    widget :downloads, span: 6
    widget :views, span: 6
  end
end
```

`label` and `url` are required. `icon` and `method` are optional. `method` is `:get`, `:post`, `:put`, `:patch`, or `:delete`. A layout hash uses the same fields with string keys. `buttons` must be a list. An unknown `method` raises `ArgumentError` when the dashboard is defined.

## Copy

Row `title`, `description`, action `label`, button `label`, and empty-state `message` are translation keys. Widget `title`, `description`, and `empty_message` are the same, and so is `Preparation.empty(message:)`. The key is stored as a String. `I18n.t` runs when the dashboard renders, so the words follow the locale of that request. Registration does not translate.

A key is a Symbol (`:"dashboards.home.title"` or `:studio_title`) or a dotted String (`"dashboards.home.title"`). Each segment is lowercase letters, digits, and underscores. A String needs at least one dot, so a sentence or a single word in quotes is rejected. `nil` omits that field. A missing action or button label is still an error. Anything else raises `ArgumentError` when the dashboard or widget is defined.

A missing key raises `I18n::MissingTranslationData` in development and test. Production uses the standard missing-translation result. There is no default that prints the key.

The gem's own sentences live in `config/locales/en.yml` under `recording_studio_dashboard`. The engine adds that directory to the I18n load path. Hosts override a key in their own locale file, and add other locales the same way.

| Key | English |
| --- | --- |
| `recording_studio_dashboard.rows.empty` | Nothing in this section |
| `recording_studio_dashboard.widgets.empty` | Nothing to show yet |
| `recording_studio_dashboard.widgets.error` | This widget could not be displayed. |

An empty row or widget uses its own message key when one was registered. With no message, it uses the gem key above.

Host copy stays in the host app:

```yaml
# config/locales/en.yml
en:
  dashboards:
    home:
      press_center: "Your press center"
      activity: "Recent activity"
      view_all: "View all"
      stats: "Stats"
```

```ruby
row :press_center, title: "dashboards.home.press_center"
```

A layout hash uses the same dotted strings (`"title" => "dashboards.home.press_center"`).

Two different widget types can share a row. Each placement has a stable id. The id defaults to the widget type id, and a second placement of the same type sets its own id.

## Register a widget

Other gems and the host register widget types. The same type can appear on many dashboards.

```ruby
RecordingStudioDashboard.register_widget(
  :recent_press_kits,
  component: RecentKitsComponent,
  default_span: 12,
  supported_spans: [6, 12],
  options: %i[limit display sort],
  empty: :message,
  empty_message: "widgets.recent_press_kits.empty"
)
```

A widget component may implement `self.prepare(context, config)`. It returns one `RecordingStudioDashboard::Preparation`.

```ruby
def self.prepare(context, config)
  items = context.recent_items(config)
  return RecordingStudioDashboard::Preparation.empty if items.nil?
  return RecordingStudioDashboard::Preparation.empty(message: "widgets.recent_press_kits.empty") if items.empty?

  limit = Integer(config.fetch(:limit, 10))
  shown = items.first(limit)
  RecordingStudioDashboard::Preparation.content(shown, truncated: items.size > limit)
end
```

`prepare` runs when that widget is rendered. The component then receives `context:`, `config:`, and `preparation:`. A missing `prepare` renders `Preparation.content(config)`. A raised error becomes `Preparation.error` for that placement and is written to the Rails log. Sibling widgets still render.

The first visible row renders immediately. Later rows wait in a lazy Turbo frame (`loading="lazy"`) whose `src` is the engine route `GET /recording_studio_dashboard/dashboards/:dashboard_id/widgets/:id`. That request prepares and renders only the one widget. The host page must load Turbo (`import "@hotwired/turbo-rails"`). Mount the engine (the install generator does this). Engine controllers inherit `config.parent_controller` (`"::ApplicationController"` by default), so the frame runs the host's before_actions and helpers. Set `config.context_builder` so the frame can rebuild the same context the page used; it receives the controller after that host setup. A request with no actor gets 401 before those filters, so a sign-in redirect does not replace the fragment. A widget the context cannot see gets 403, and `prepare` does not run. The frame is rendered with `layout false`.

Opt a widget into the first paint with `loading: :eager`, on the placement or the widget type. Opt a first-row widget out with `loading: :lazy`. A deferred widget keeps a row action on the first response, because the list length is not known yet. Use `loading: :eager` when that action should appear only after `prepare` reports `truncated: true`. A deferred widget with empty policy `:hide` keeps its column until the frame loads. The frame response stays HTML and includes a turbo-stream `remove` for that grid cell, so the cell leaves the row. Policies `:message`, `:placeholder`, and `:custom` keep the column. When that removal leaves the row with no cells, the row and its heading leave too. `collapse: :expand` assigns spans while the row is composed. A deferred `:hide` removal does not assign new spans. A remaining card keeps its span and starts at the first free column.

```ruby
widget :recent_press_kits, span: 12, loading: :eager
```

A widget can cache its rendered output. Implement `self.cache_key(context, config)` and return a version string. The fragment key is that version, the placement id, the actor, and the root when the context responds to `root_recording` or `root`. No `cache_key`, or a nil return, means the widget is not cached. Pass `actor:` into `component` / `present` so two people never share a fragment. Put anything else that changes the output, including which workspace is open when the context does not expose a root, in `cache_key`.

Cached HTML expires. The default is 12 hours (`config.widget_cache_expires_in`). Every cached fragment is stored with that lifetime, so a signed file URL inside the HTML is not served after it dies. Implement `self.cache_expires_in(context, config)` and return a duration when one widget should expire sooner. Return nil to keep the engine default.

```ruby
def self.cache_key(context, config)
  "kits-#{context.workspace_id}-#{config[:limit]}"
end

def self.cache_expires_in(_context, _config)
  1.hour
end
```

A widget can draw its own loading shape. Implement `self.placeholder(context, config)` and return a ViewComponent. The frame uses that component inside the lazy Turbo placeholder, when `prepare` returns `Preparation.loading`, and when empty policy `:placeholder` keeps the column. No `placeholder`, or a nil return, keeps the default Flatpack rectangle skeleton. Keep `.placeholder` pure. It runs on the first paint of a deferred widget, before `prepare`, so a database query there defeats lazy loading.

```ruby
def self.placeholder(_context, config)
  MetricSkeletonComponent.new(label: config[:label])
end
```

`nil` stays empty. A metric that measured zero returns `Preparation.content(0)`.

The widget chooses Flatpack components for its content. A collection can render `FlatPack::Grid` or `FlatPack::Carousel`. The dashboard does not register the cards inside that collection.

## Visibility and empty states

Permission runs before `prepare`. A false permission drops the placement and does not load its data. A `visible_if` symbol is sent to the context. A callable receives the context. A hidden placement takes no columns.

Empty policies are `:hide`, `:message`, `:placeholder`, and `:custom`. `:hide` removes the placement. The other three keep the width and render Flatpack empty state, the widget placeholder (or the default skeleton), or `empty_state.component`.

```ruby
widget :getting_started, span: 6 do
  visible_if :onboarding_incomplete?
end
```

When every placement in a row is gone, the row drops, including its title and action. Set a row `empty:` policy when the heading should remain. An empty or short list does not show the heading action. Pass `truncated: true` on `Preparation.content` when more items exist than the widget showed.

```ruby
row :vacant, title: "dashboards.home.vacant", empty: { policy: :message, message: "dashboards.home.vacant_empty" } do
  widget :recent_items, config: { source: "empty" }
end
```

## Width

An integer `span:` is a 12-column width. The grid map turns that into a Flatpack `span:` hash. Spans 4, 5, and 6 fill the two base tracks, so they are full width on phones and keep their `md` / `lg` widths. Spans 1-3 stay one of two tracks at base. Spans 7-12 already use `base: 2`.

A placement may pass a hash instead:

```ruby
widget :press_center_overview, span: { base: 2, lg: 6 }
```

Keys must be Flatpack Grid breakpoints (`base`, `sm`, `md`, `lg`, `xl`). Each value must fit that breakpoint's track count on `cols: 12` (base and `sm` are 1-2, `md` is 1-4, `lg` and `xl` are 1-12). A valid hash goes to `grid.with_item(span:)` as written. A bad key or value raises `ArgumentError` when the dashboard is defined.

Collapse math and `data-dashboard-span` use the `:lg` value, or the largest value when `:lg` is missing. `:expand` that still has leftover columns writes integer spans. `:preserve` and rows that already fill 12 keep a hash as configured.

## Width after a widget leaves

`collapse: :expand` is the default. Remaining widgets share the freed columns, up to 12. `collapse: :preserve` keeps each configured span. Spans that already sum to 12 stay as configured.

```ruby
row :overview, title: "dashboards.home.overview", collapse: :expand do
  widget :profile, span: 6
  widget :setup, span: 6
end
```

If `setup` is hidden, `profile` renders at span 12. The composer does that before render, and only for placements it has already dropped. A deferred `:hide` widget is still present then, so its span is already assigned. When the frame later removes the cell, the other cards keep those spans.

## Fixed, personalised, and user-created dashboards

`:fixed` ignores stored overrides. No preference row is read.

`:personalised` allows row order, widget order, hide, resize, and add. A `mandatory: true` placement ignores hide. `RecordingStudioDashboard::Preference` stores only the override keys that differ from the definition. `recording_studio_dashboard:migrations` creates `recording_studio_dashboard_preferences`.

`:user_created` uses the same override flags. Build the definition with `definition_from_layout` when the layout is persisted data. The layout names registered widget ids. Pass the header component at render time. The dummy `StudioBoard` is a Recording with `root: false` and `allowed_parent_types: ["Workspace"]`. Fixed and personalised dashboards stay in code.

## Dummy app

`test/dummy` is a host. Sign in at `/users/sign_in` with `admin@admin.com` / `Password`.

- `/` renders the fixed home dashboard.
- `/dashboards/carousel` reuses the recent-items widget as a Flatpack carousel.
- `/dashboards/expanded` hides the checklist, so the overview fills the row.
- `/dashboards/empty` drops hidden rows and shows a row-level empty message.
- `/dashboards/personalised` stores a hide override for the checklist.
- `/dashboards/restricted` denies the metric permission before `prepare`.
- `/studio_boards/:id` renders a user-created board from its layout.

Phone and desktop captures of the home board, including a span 6 widget, live in `docs/recording_studio_dashboard/screenshots/`.

Open port 3000 after the Cloud Agent setup in `.cursor/`. Dummy credentials use the shared RecordingStudio development master key.

## Tech stack

| Component | Version |
| --- | --- |
| Ruby | 3.3+ |
| Rails | 8.1+ |
| PostgreSQL | 16 |
| Tailwind CSS | 4 |
| RecordingStudio | 7.0+ (`>= 7.0, < 8.0` in the gemspec; dummy GitHub tag `v7.17.0`) |
| Accessible | dummy GitHub tag `v0.70.0` |
| Trashable | dummy GitHub tag `v1.3.4` (`require: false`) |
| Root Switchable | dummy GitHub tag `v0.22.1` |
| Metrics | dummy GitHub tag `v0.11.1` |
| Cache | dummy GitHub tag `v0.10.0` |
| Flatpack | `>= 0.1.331, < 1.0` in the gemspec; dummy GitHub tag `v0.5.42` |
| Devise | current dummy pin |

Capability mixins stay opt-in. Installing this gem does not enable a mixin on host types. The dummy Workspace enables Accessible on its own. Use `RecordingStudio::Hooks` and `RecordingStudio::Services::BaseService` from core. This gem does not copy those classes.

## Documentation

Architecture and the registration reference live in `docs/recording_studio_dashboard/ARCHITECTURE.md`.
