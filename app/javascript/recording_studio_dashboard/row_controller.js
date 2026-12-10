import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  connect() {
    this.observer = new MutationObserver(() => this.dropIfNoCells())
    this.observer.observe(this.element, { childList: true, subtree: true })
  }

  disconnect() {
    this.observer.disconnect()
  }

  dropIfNoCells() {
    if (this.element.querySelector("[data-dashboard-cell]")) return

    this.observer.disconnect()
    this.element.remove()
  }
}
