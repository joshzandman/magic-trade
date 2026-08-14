import { Controller } from "@hotwired/stimulus"

// Counts remaining seconds until a new Unsplash banner can be selected.
export default class extends Controller {
  static targets = ["count", "waiting", "ready"]
  static values = { endsAt: String }

  connect() {
    this.tick()
    this.timer = setInterval(() => this.tick(), 250)
  }

  disconnect() {
    this.stop()
  }

  tick() {
    const remaining = Math.max(0, Math.ceil((Date.parse(this.endsAtValue) - Date.now()) / 1000))
    if (this.hasCountTarget) this.countTarget.textContent = remaining
    if (remaining <= 0) this.reveal()
  }

  reveal() {
    this.stop()
    if (!this.hasReadyTarget || !this.hasWaitingTarget) return

    this.waitingTarget.replaceWith(this.readyTarget.content.cloneNode(true))
  }

  stop() {
    if (!this.timer) return
    clearInterval(this.timer)
    this.timer = null
  }
}
