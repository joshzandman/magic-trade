import { Controller } from "@hotwired/stimulus"

// Caps the admin Live activity list as new events stream in.
export default class extends Controller {
  static values = { limit: { type: Number, default: 20 } }

  connect() {
    this.trim()
    this.observer = new MutationObserver(() => this.trim())
    this.observer.observe(this.element, { childList: true })
  }

  disconnect() {
    this.observer?.disconnect()
  }

  trim() {
    Array.from(this.element.children).slice(this.limitValue).forEach((el) => el.remove())
  }
}
