# Dashboard architecture

A dashboard is an ordered list of rows. A row is an ordered list of widget placements. A placement names a registered widget type and carries that placement's span and config. The widget component owns the content inside the placement.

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

Flatpack draws cards, grids, carousels, empty states, and alerts. This gem decides which placements remain and how wide they are.

A row heading is a Flatpack section title, any visible heading buttons, and an optional action. `title_size` is `:lg`, `:md`, or `:sm`. The default is `:lg`. `row_title_size` in the definition block sets the default for rows that follow it and omit `title_size`. A layout hash accepts `row_title_size` beside `rows`, and `title_size` on each row. An unknown size raises `ArgumentError` while the dashboard is defined. `description` is the section title subtitle when the row has a title. A description without a title is not rendered. Personalised overrides and `definition_from_layout` keep the size and description on the row. The composer keeps a registered action when any eager widget's preparation is truncated, or when the row still has a deferred widget. Heading buttons stay in declared order, to the left of that action, unless a button's own `visible_if` is false. The title uses Flatpack section title spacing `:none`, and the row uses a small gap above the widget grid. The dashboard stack uses Tailwind `gap-12` between the header and each row. The header and the section title use `.fp-on-backdrop` so page text follows a layout photo. The action and the heading buttons are medium Flatpack default buttons and stay outside that class, in one group with the same gap. Default button text aliases `--surface-content-color`, which the class retargets, so a filled pill inside it would paint light type on a light fill. The widget grid does not use the class, so cards and other widget text keep their own color.

## Render order

`Composer` follows this order.

1. Load the definition from the registry, or from `definition_from_layout`.
2. Read the trusted context and, when the policy stores preferences, the actor's override row.
3. Apply permitted overrides. Mandatory placements stay when hide is requested.
4. Skip a row whose `visible_if` is false. Children of that row are not prepared.
5. Skip a placement that fails `permission`, the widget type `visible_if`, or the placement `visible_if`. `prepare` does not run.
6. The first visible row is eager. Later rows are deferred unless a placement or widget type sets `loading:`.
7. Call `prepare` for each eager placement. Deferred placements are not prepared.
8. Drop empty eager placements whose policy is `:hide`. A deferred placement stays. When its frame loads empty under `:hide`, the HTML response removes that grid cell. If the row then has no cells, the row leaves with its heading. `:message`, `:placeholder`, and `:custom` keep the cell. `collapse: :expand` does not widen the cards that remain after that removal.
9. Drop a row that has no placements left and whose empty policy is `:hide`.
10. Assign effective spans, then render. Deferred placements render a lazy Turbo frame. The frame request prepares that placement only.

## Lazy frame request

`GET /recording_studio_dashboard/dashboards/:dashboard_id/widgets/:id` renders one placement. `RecordingStudioDashboard::ApplicationController` inherits `config.parent_controller`. The default is `"::ApplicationController"`. Host before_actions and helpers run on that request, and `context_builder` is called with the controller afterwards.

`WidgetsController` sets `layout false`, so the response stays the turbo frame.

No resolved actor returns 401 before the parent before_actions. A permission or `visible_if` failure returns 403. A missing placement returns 404. `prepare` does not run for those responses. The actor used for the context is the one `config.actor` returns, or the Warden user, or `RecordingStudio.configuration.actor`. The frame assigns `Current.actor` only when the host left it blank.

One widget error is logged and shown as an alert. The rest of the dashboard still renders. The alert title is `recording_studio_dashboard.widgets.error`.

## Copy

Visitor-facing registration fields are I18n keys, not sentences. That covers row `title` and `description`, action `label`, button `label`, empty-state `message`, widget `title`, `description`, and `empty_message`, and `Preparation.empty(message:)`.

A key is a Symbol (`:"dashboards.home.title"`) or a dotted String (`"dashboards.home.title"`). Segments are lowercase letters, digits, and underscores. A String must contain a dot. The builder stores the key as a String and does not call `I18n.t`. The row and widget frame translate when they render, so a later request in another locale sees that locale's copy.

`nil` leaves the field off. A plain sentence, an undotted String, or any other object raises `ArgumentError` while the dashboard or widget is defined. In development and test a missing translation raises `I18n::MissingTranslationData`. Production keeps Rails' usual missing-translation result.

The engine loads `config/locales/en.yml`. Those keys are the fallbacks when a row or widget has no message of its own:

| Key | English |
| --- | --- |
| `recording_studio_dashboard.rows.empty` | Nothing in this section |
| `recording_studio_dashboard.widgets.empty` | Nothing to show yet |
| `recording_studio_dashboard.widgets.error` | This widget could not be displayed. |

A host overrides any of those keys, or adds another locale, in the app's `config/locales`. Row and widget copy for the product lives in the host locale file and is passed in as a key. A layout hash uses the same dotted strings.

## Single card

```ruby
RecordingStudioDashboard.register_widget :overview, component: OverviewComponent, default_span: 6

row :studio, title: "dashboards.home.studio" do
  widget :overview, span: 6
end
```

`OverviewComponent` renders one card. The dashboard only supplies the column span. Card headings in the dummy widgets use Flatpack `SectionTitle` (`size: :md`, `spacing: :none`, `level: :h3`).

## Collection

```ruby
row :activity, title: "dashboards.home.activity" do
  widget :recent_items, span: 12, config: { limit: 10, display: :carousel, sort: :recent_activity }
end
```

`recent_items` is one placement. The component reads `config[:display]` and renders a Flatpack carousel or a grid of cards. Those cards are not widget registrations.

## Metric

```ruby
RecordingStudioDashboard.register_widget(
  :metric,
  component: MetricComponent,
  default_span: 6,
  options: %i[label value],
  empty: :message,
  empty_message: "widgets.metric.empty",
  permission: ->(context) { context.permit_metrics? }
)

row :stats, title: "dashboards.home.stats" do
  widget :metric, id: :downloads, span: 6, config: { label: "Downloads", value: 128 }
  widget :metric, id: :views, span: 6, config: { label: "Views", value: 0 }
end
```

`downloads` and `views` share the metric type and keep separate config. `value: 0` is content. A `nil` value is empty and shows the message. `permit_metrics?` runs before `prepare`.

## Two widgets in one row

```ruby
row :studio, title: "dashboards.home.studio" do
  widget :overview, span: 6, mandatory: true
  widget :checklist, span: 6 do
    visible_if :onboarding_incomplete?
  end
end
```

The overview and the checklist are different types. Their components do not share a layout object.

## Conditional visibility

`visible_if :onboarding_incomplete?` calls that method on the context. A proc is called with the context. False removes the placement from the row.

A row `visible_if` that is false removes the row, its heading, its buttons, and its action. Placements in that row are not prepared. A heading button `visible_if` hides that button and leaves the rest of the row.

## Empty state

Placement and widget empty policies use the same names.

| Policy | Result |
| --- | --- |
| `:hide` | The placement is removed. A row with no placements left is removed too. |
| `:message` | Flatpack empty state. The title is the preparation message key, then the configured message key, then `recording_studio_dashboard.widgets.empty`. |
| `:placeholder` | The widget `placeholder` component, or the default Flatpack skeleton. |
| `:custom` | The configured component, with `context:`, `config:`, and `preparation:`. |

A row can set `empty: { policy: :message, message: "dashboards.home.vacant_empty" }` so the heading remains after its widgets are empty. `message` is a translation key. With no message, the row uses `recording_studio_dashboard.rows.empty`.

## Width

Integer `span:` values are 12-column widths. `WidgetFrameComponent::ITEM_SPANS` maps them onto Flatpack Grid `cols: 12`. Spans 4-6 use `base: 2` so they fill a phone row. Spans 1-3 stay `base: 1`. A placement may pass a hash such as `{ base: 2, lg: 6 }` instead. `DefinitionBuilder` validates keys against Flatpack Grid breakpoints and values against that breakpoint's track count. A valid hash is passed to `grid.with_item(span:)`. Integers still go through `item_span`.

Collapse `:expand` / `:preserve` and `data-dashboard-span` use the `:lg` value, or the largest value when `:lg` is missing. When `:expand` redistributes leftover columns, the laid span becomes an integer.

## Expansion

`:expand` gives leftover columns to the widgets that remain. Earlier widgets receive the remainder first. Each span stays inside 1..12. `:preserve` leaves the configured spans in place. The default is `:expand`. Hash placements that already fill 12 keep the hash.

## Policies

| Policy | Stored overrides | Recording |
| --- | --- | --- |
| `:fixed` | Ignored. Preferences are not read. | None. |
| `:personalised` | Row order, placement order, hidden placements, spans, and added placements. | None. The definition stays in code. |
| `:user_created` | Same flags as personalised. | Optional. `definition_from_layout` reads a layout hash of registered widget ids. |

`Overrides#to_h` omits empty keys. A hide of one placement stores `{ "hidden_placements" => ["checklist"] }` and does not copy the default rows.

A custom `Policy` may turn individual flags on. `Policy.resolve` accepts `:fixed`, `:personalised`, `:user_created`, or a `Policy` instance.

## Widget contract

`register_widget` accepts `component`, `title`, `description`, `default_span`, `supported_spans`, `options`, `permission`, `visible_if`, `empty`, `empty_message`, `empty_component`, and `loading`. `title`, `description`, and `empty_message` are translation keys. A type `visible_if` applies to every placement of that widget. `loading` is `:eager` or `:lazy`. Omit it and the first visible row is eager and every later row is lazy. A placement `loading:` replaces the type.

`self.cache_key(context, config)` on the component opts that widget into a fragment cache. The key adds the actor and the root (`context.root_recording` or `context.root`). Without `cache_key`, nothing is cached. The fragment expires after `config.widget_cache_expires_in` (12 hours). `self.cache_expires_in(context, config)` replaces that duration for one widget. A nil return keeps the engine default.

`self.placeholder(context, config)` on the component returns the ViewComponent shown while a deferred widget waits, while `prepare` returns `Preparation.loading`, and while empty policy `:placeholder` keeps the column. Without `placeholder`, or with a nil return, the frame uses the default Flatpack rectangle skeleton. Keep `.placeholder` pure. It runs on the first paint of a deferred widget, before `prepare`, so a database query there defeats lazy loading.

Unknown `config` keys raise `ArgumentError` at registration time. A span outside `supported_spans` raises too.

`Preparation` states are `:content`, `:empty`, `:loading`, and `:error`. `Preparation.content(data, truncated: true)` marks a list that has more items than the widget showed. `truncated` defaults to false. Empty, loading, and error are never truncated. Not permitted and not applicable never become preparations. Those placements are omitted before `prepare`. A row `action` stays when a remaining eager widget is truncated, or when a deferred widget is still in the row. Heading `buttons` stay whether or not a widget is truncated.
