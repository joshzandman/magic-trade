import { Controller } from "@hotwired/stimulus"

// Enables "Update tracking" only after the number changes.
export default class extends Controller {
  static targets = ["input", "submit"]
  static values = { original: { type: String, default: "" } }

  connect() {
    this.sync = this.sync.bind(this)
    this.element.addEventListener("input", this.sync)
    this.element.addEventListener("change", this.sync)
    this.sync()
  }

  disconnect() {
    this.element.removeEventListener("input", this.sync)
    this.element.removeEventListener("change", this.sync)
  }

  sync() {
    if (!this.hasSubmitTarget || !this.hasInputTarget) return

    const changed = this.inputTarget.value.trim() !== this.originalValue.trim()
    this.submitTarget.disabled = !changed
  }
}
