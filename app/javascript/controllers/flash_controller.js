import { Controller } from "@hotwired/stimulus"

// Auto-dismiss flash notices/alerts after a few seconds.
export default class extends Controller {
  static targets = ["message"]
  static values = { timeout: { type: Number, default: 4000 } }

  connect() {
    this.timer = setTimeout(() => this.dismiss(), this.timeoutValue)
  }

  disconnect() {
    if (this.timer) clearTimeout(this.timer)
  }

  dismiss() {
    const el = this.hasMessageTarget ? this.messageTarget : this.element
    el.classList.add("opacity-0")
    setTimeout(() => this.element.remove(), 300)
  }
}
