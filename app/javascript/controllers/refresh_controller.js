import { Controller } from "@hotwired/stimulus"

// Shows the page again every so many seconds, in place. A page nobody looks at waits.
export default class extends Controller {
  static values = { every: Number }

  connect() { this.wait() }
  disconnect() { clearTimeout(this.timer) }
  everyValueChanged() { this.wait() }

  wait() {
    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.again(), this.everyValue * 1000)
  }

  again() {
    if (!document.hidden) window.Turbo.visit(location.href, { action: "replace" })
    this.wait()
  }
}
