import { Controller } from "@hotwired/stimulus"

// Enables the delete-account button only when the field equals DELETE.
export default class extends Controller {
  static targets = ["input", "button"]
  static values = { word: { type: String, default: "DELETE" } }

  connect() {
    this.sync()
  }

  sync() {
    if (!this.hasInputTarget || !this.hasButtonTarget) return

    const ok = this.inputTarget.value.trim() === this.wordValue
    this.buttonTarget.disabled = !ok
  }
}
