# frozen_string_literal: true

require "test_helper"
require "base64"
require "net/http"
require "securerandom"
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

    assert_equal 1280, payload.fetch("width"), payload.inspect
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

    assert_equal 390, payload.fetch("width"), payload.inspect
    assert_equal "grid", payload.fetch("display"), payload.inspect
    assert_equal false, payload.fetch("quietCell"), payload.inspect
    assert_equal false, payload.fetch("quietRow"), payload.inspect
    assert_equal true, payload.fetch("messages"), payload.inspect
    assert_equal true, payload.fetch("left"), payload.inspect
    assert_operator payload.fetch("ratio"), :>, 0.85
  end

  private

  def layout_at(width, height)
    profile = Dir.mktmpdir("chrome-profile")
    log = File.join(profile, "chrome.log")
    port = free_port
    pid = spawn(
      ENV.to_h.merge("DBUS_SESSION_BUS_ADDRESS" => "/dev/null"),
      chrome_binary, "--headless=new", "--no-sandbox", "--disable-gpu", "--disable-dev-shm-usage",
      "--no-first-run", "--disable-extensions", "--disable-background-networking", "--hide-scrollbars",
      "--window-size=#{width},#{height}", "--remote-allow-origins=*",
      "--user-data-dir=#{profile}", "--remote-debugging-port=#{port}", "about:blank",
      pgroup: true, out: log, err: log
    )
    page = debugger_page(port)
    browser = ChromeDevtools.new(debugger_version(port).fetch("webSocketDebuggerUrl"))
    window = browser.command("Browser.getWindowForTarget", targetId: page.fetch("id"))
    browser.command("Browser.setWindowBounds", windowId: window.fetch("windowId"),
                    bounds: { "width" => width, "height" => height, "windowState" => "normal" })
    socket = ChromeDevtools.new(page.fetch("webSocketDebuggerUrl"))
    socket.command("Page.navigate", url: page_url)
    text = wait_for_layout(socket)
    JSON.parse(text)
  rescue StandardError => error
    detail = File.file?(log) ? File.read(log).lines.last(20).join : ""
    flunk("#{error.message}\n#{detail}")
  ensure
    browser&.close
    socket&.close
    stop_chrome(pid)
    FileUtils.remove_entry(profile) if profile && File.directory?(profile)
  end

  def stop_chrome(pid)
    return unless pid

    Process.kill("TERM", -pid)
    Process.wait(pid)
  rescue Errno::ESRCH, Errno::ECHILD
    nil
  end

  def debugger_version(port)
    JSON.parse(Net::HTTP.get(URI("http://127.0.0.1:#{port}/json/version")))
  end

  def debugger_page(port)
    Timeout.timeout(10) do
      loop do
        pages = JSON.parse(Net::HTTP.get(URI("http://127.0.0.1:#{port}/json/list")))
        page = pages.find { |entry| entry["type"] == "page" }
        return page if page
      rescue Errno::ECONNREFUSED, Errno::ECONNRESET, EOFError
        sleep 0.05
      end
    end
  end

  def wait_for_layout(socket)
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 8
    loop do
      result = socket.command(
        "Runtime.evaluate",
        expression: "document.getElementById('layout').textContent",
        returnByValue: true
      )
      text = result.dig("result", "value").to_s
      return text if text.start_with?("{")
      raise "layout stayed at #{text.inspect}" if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline

      sleep 0.05
    end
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
              display: grid ? getComputedStyle(grid).display : null,
              width: window.innerWidth
            }
            document.getElementById("layout").textContent = JSON.stringify(payload)
          }
          // Turbo waits for a paint before a stream runs. Headless often never paints.
          // A hidden document runs that same stream on the next timer.
          Object.defineProperty(document, "visibilityState", { configurable: true, get: () => "hidden" })
          document.querySelectorAll("turbo-frame").forEach((frame) => {
            if (frames[frame.id] != null) frame.innerHTML = frames[frame.id]
          })
          setTimeout(() => setTimeout(publish, 0), 0)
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

class ChromeDevtools
  def initialize(url)
    uri = URI(url)
    @socket = TCPSocket.new(uri.host, uri.port)
    key = Base64.strict_encode64(SecureRandom.bytes(16))
    @socket.write(
      "GET #{uri.request_uri} HTTP/1.1\r\nHost: #{uri.host}:#{uri.port}\r\n" \
      "Upgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Key: #{key}\r\n" \
      "Sec-WebSocket-Version: 13\r\n\r\n"
    )
    header = +""
    header << @socket.readpartial(1024) until header.include?("\r\n\r\n")
    raise "Chrome debugger refused the connection" unless header.start_with?("HTTP/1.1 101")

    @id = 0
  end

  def command(method, params = {})
    @id += 1
    message = { id: @id, method: method }
    message[:params] = params unless params.empty?
    write_frame(0x1, JSON.generate(message))
    loop do
      reply = JSON.parse(read_text)
      next unless reply["id"] == @id

      raise reply["error"].inspect if reply["error"]

      return reply["result"]
    end
  end

  def close
    @socket.close
  rescue IOError
    nil
  end

  private

  def write_frame(opcode, payload)
    bytes = payload.b
    mask = SecureRandom.bytes(4)
    masked = bytes.bytes.map.with_index { |byte, index| (byte ^ mask.getbyte(index % 4)) }.pack("C*")
    header = [0x80 | opcode].pack("C")
    length = bytes.bytesize
    if length < 126
      header << [0x80 | length].pack("C")
    elsif length < 65_536
      header << [0xFE].pack("C") << [length].pack("n")
    else
      header << [0xFF].pack("C") << [length].pack("Q>")
    end
    @socket.write(header + mask + masked)
  end

  def read_text
    loop do
      opcode, data = read_frame
      return data if opcode == 1
      raise "Chrome closed the debugger" if opcode == 8

      write_frame(0xA, data) if opcode == 9
    end
  end

  def read_frame
    first, second = @socket.read(2).unpack("CC")
    opcode = first & 0x0f
    length = second & 0x7f
    length = @socket.read(2).unpack1("n") if length == 126
    length = @socket.read(8).unpack1("Q>") if length == 127
    mask = @socket.read(4) if second.anybits?(0x80)
    data = length.zero? ? +"" : @socket.read(length)
    if mask
      data = data.bytes.map.with_index { |byte, index| (byte ^ mask.getbyte(index % 4)) }.pack("C*")
    end
    [opcode, data]
  end
end
