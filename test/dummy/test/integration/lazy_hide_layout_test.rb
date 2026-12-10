# frozen_string_literal: true

require "test_helper"
require "open3"
require "socket"

class LazyHideLayoutTest < ViewComponent::TestCase
  setup do
    @root = Pathname.new(Dir.mktmpdir("lazy-hide"))
    write_assets
    frames = write_frames
    write_page(frames)
    @server = start_server
  end

  teardown do
    stop_server
    FileUtils.remove_entry(@root.to_s) if @root
  end

  test "a removed hide cell lets the next card start at column 1 on a desktop row" do
    payload = layout_at(1280, 900)

    assert_equal "grid", payload.fetch("display"), payload.inspect
    assert_equal false, payload.fetch("quietCell"), payload.inspect
    assert_equal false, payload.fetch("quietRow"), payload.inspect
    assert_equal true, payload.fetch("messages"), payload.inspect
    assert_equal true, payload.fetch("left"), payload.inspect
    assert_operator payload.fetch("ratio"), :>, 0.35
    assert_operator payload.fetch("ratio"), :<, 0.65
  end

  test "a removed hide cell lets the next card fill the phone row and an empty row leaves" do
    payload = layout_at(390, 844)

    assert_equal "grid", payload.fetch("display"), payload.inspect
    assert_equal false, payload.fetch("quietCell"), payload.inspect
    assert_equal false, payload.fetch("quietRow"), payload.inspect
    assert_equal true, payload.fetch("messages"), payload.inspect
    assert_equal true, payload.fetch("left"), payload.inspect
    assert_operator payload.fetch("ratio"), :>, 0.85
  end

  private

  def layout_at(width, height)
    html = dump_dom(width, height)
    match = html.match(%r{<pre id="layout">([^<]*)</pre>})
    flunk("layout result missing\n#{html}") unless match

    JSON.parse(CGI.unescapeHTML(match[1]))
  end

  def dump_dom(width, height)
    2.times do
      output = chrome_dom(width, height)
      return output if output.include?('"quietCell"')
    end
    chrome_dom(width, height)
  end

  def chrome_dom(width, height)
    profile = Dir.mktmpdir("chrome-profile")
    command = [
      "timeout", "25", chrome_binary, "--headless=new", "--no-sandbox", "--disable-gpu",
      "--disable-dev-shm-usage", "--user-data-dir=#{profile}", "--window-size=#{width},#{height}",
      "--virtual-time-budget=10000", "--dump-dom", page_url
    ]
    output, status = Open3.capture2(*command)
    flunk("chrome exited #{status.exitstatus}") unless status.success?

    output
  ensure
    FileUtils.remove_entry(profile) if profile && File.directory?(profile)
  end

  def page_url
    "http://127.0.0.1:#{@port}/index.html"
  end

  def chrome_binary
    stable = "/usr/bin/google-chrome-stable"
    return stable if File.executable?(stable)

    env = ENV["CHROME_PATH"] || ENV["CHROME_BIN"]
    return env if env && File.executable?(env)

    flunk("Chrome is required for the lazy hide layout test")
  end

  def write_assets
    FileUtils.cp(stimulus_path, @root.join("stimulus.js"))
    FileUtils.cp(turbo_path, @root.join("turbo.js"))
    FileUtils.cp(controller_path, @root.join("row_controller.js"))
    FileUtils.cp(Rails.root.join("app/assets/builds/tailwind.css"), @root.join("tailwind.css"))
  end

  def write_frames
    {
      frame_id(:quiet_messages) => frame_markup(empty_widget(:quiet_messages)),
      frame_id(:kept_card) => frame_markup(kept_widget),
      frame_id(:quiet_left) => frame_markup(empty_widget(:quiet_left)),
      frame_id(:quiet_right) => frame_markup(empty_widget(:quiet_right))
    }
  end

  def write_page(frames)
    rows = render_rows
    rows = rows.gsub(/\sloading="lazy"/, "").gsub(/\ssrc="[^"]*"/, "")
    @root.join("index.html").write(<<~HTML)
      <!DOCTYPE html>
      <html>
      <head>
        <meta charset="utf-8">
        <link rel="stylesheet" href="/tailwind.css">
        <script type="importmap">
          { "imports": { "@hotwired/stimulus": "/stimulus.js" } }
        </script>
        <script type="module" src="/turbo.js"></script>
        <script type="module">
          import { Application } from "@hotwired/stimulus"
          import RowController from "/row_controller.js"
          const application = Application.start()
          application.register("recording-studio-dashboard--row", RowController)
          const frames = #{JSON.generate(frames)}
          function publish() {
            const kept = document.querySelector("[data-dashboard-cell=kept_card]")
            const grid = kept && kept.parentElement
            const keptBox = kept && kept.getBoundingClientRect()
            const gridBox = grid && grid.getBoundingClientRect()
            const payload = {
              quietCell: !!document.getElementById(#{JSON.generate(cell_id(:quiet_messages))}),
              quietRow: !!document.querySelector("[data-dashboard-row=quiet_week]"),
              messages: !!document.querySelector("[data-dashboard-row=messages]"),
              left: !!(keptBox && gridBox && Math.abs(keptBox.left - gridBox.left) < 2),
              ratio: keptBox && gridBox && gridBox.width ? keptBox.width / gridBox.width : 0,
              display: grid ? getComputedStyle(grid).display : null
            }
            document.getElementById("layout").textContent = JSON.stringify(payload)
          }
          // A visible document waits for another animation frame before a stream runs.
          // Headless virtual time does not paint that frame, so the remove never lands.
          Object.defineProperty(document, "visibilityState", { configurable: true, get: () => "hidden" })
          document.querySelectorAll("turbo-frame").forEach((frame) => {
            if (frames[frame.id] != null) frame.innerHTML = frames[frame.id]
          })
          setTimeout(publish, 50)
        </script>
      </head>
      <body>
        #{rows}
        <pre id="layout">waiting</pre>
      </body>
      </html>
    HTML
  end

  def render_rows
    safe_join = render_inline(messages_row).to_s + render_inline(quiet_row).to_s
    safe_join
  end

  def frame_markup(widget)
    render_inline(
      RecordingStudioDashboard::WidgetFrameComponent.new(
        widget: widget, context: Object.new, dashboard_id: :columns, inline: true
      )
    )
    frame = Nokogiri::HTML.fragment(rendered_content).at_css("turbo-frame")
    frame.inner_html
  end

  def messages_row
    row(:messages, "dummy.rows.messages", [empty_widget(:quiet_messages, prepared: false), kept_widget(prepared: false)])
  end

  def quiet_row
    row(:quiet_week, "dummy.rows.quiet_week", [
          empty_widget(:quiet_left, prepared: false),
          empty_widget(:quiet_right, prepared: false)
        ])
  end

  def row(id, title, widgets)
    laid = RecordingStudioDashboard::LaidRow.new(
      id: id, title: title, description: nil, title_size: :lg, action: nil, buttons: [],
      spacing: :lg, widgets: widgets, empty_state: RecordingStudioDashboard::EmptyState.hide
    )
    RecordingStudioDashboard::RowComponent.new(row: laid, context: Object.new, dashboard_id: :columns)
  end

  def empty_widget(id, prepared: true)
    laid_widget(
      id: id,
      component: Demo::RecentItemsComponent,
      preparation: prepared ? RecordingStudioDashboard::Preparation.empty : nil,
      empty_state: RecordingStudioDashboard::EmptyState.hide,
      loading: :lazy
    )
  end

  def kept_widget(prepared: true)
    laid_widget(
      id: :kept_card,
      component: Demo::OverviewComponent,
      preparation: prepared ? RecordingStudioDashboard::Preparation.content(summary: "Studio Workspace is ready") : nil,
      empty_state: RecordingStudioDashboard::EmptyState.hide,
      loading: :lazy
    )
  end

  def laid_widget(id:, component:, preparation:, empty_state:, loading:)
    RecordingStudioDashboard::LaidWidget.new(
      id: id, widget: :note, span: 6, component: component, config: {},
      preparation: preparation, empty_state: empty_state, loading: loading
    )
  end

  def frame_id(placement_id)
    RecordingStudioDashboard::WidgetFrameComponent.dom_id("columns", placement_id)
  end

  def cell_id(placement_id)
    RecordingStudioDashboard::WidgetFrameComponent.cell_dom_id("columns", placement_id)
  end

  def stop_server
    return unless @server_pid

    Process.kill("TERM", @server_pid)
    Process.wait(@server_pid)
  rescue Errno::ESRCH, Errno::ECHILD
    nil
  end

  def start_server
    @port = free_port
    @server_pid = spawn(
      "python3", "-m", "http.server", @port.to_s, "--bind", "127.0.0.1",
      chdir: @root.to_s, out: File::NULL, err: File::NULL
    )
    Timeout.timeout(5) do
      loop do
        TCPSocket.new("127.0.0.1", @port).close
        break
      rescue Errno::ECONNREFUSED, Errno::ECONNRESET
        sleep 0.02
      end
    end
    @port
  end

  def free_port
    socket = TCPServer.new("127.0.0.1", 0)
    socket.addr[1]
  ensure
    socket&.close
  end

  def stimulus_path
    Pathname.new(Gem.loaded_specs.fetch("stimulus-rails").full_gem_path)
            .join("app/assets/javascripts/stimulus.js")
  end

  def turbo_path
    Pathname.new(Gem.loaded_specs.fetch("turbo-rails").full_gem_path)
            .join("app/assets/javascripts/turbo.min.js")
  end

  def controller_path
    RecordingStudioDashboard::Engine.root.join("app/javascript/recording_studio_dashboard/row_controller.js")
  end
end
