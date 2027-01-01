import { Controller } from "@hotwired/stimulus"

// What the reader has opened stays open: the page as the server draws it has it closed
const keepOpen = event => { if (event.target.localName === "details" && event.detail.attributeName === "open") event.preventDefault() }

// Shows the page again every so many seconds, in place. A page nobody looks at waits.
export default class extends Controller {
  static values = { every: Number }

  connect() {
    this.element.addEventListener("turbo:before-morph-attribute", keepOpen)
    this.wait()
  }

  disconnect() {
    this.element.removeEventListener("turbo:before-morph-attribute", keepOpen)
    clearTimeout(this.timer)
  }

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
