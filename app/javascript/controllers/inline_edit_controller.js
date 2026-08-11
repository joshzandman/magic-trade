import { Controller } from "@hotwired/stimulus"

// Toggles between display mode and inline edit form for a profile field row.
export default class extends Controller {
  static targets = ["display", "form", "focus"]

  edit(event) {
    event.preventDefault()
    this.displayTarget.classList.add("hidden")
    this.formTarget.classList.remove("hidden")
    if (this.hasFocusTarget) {
      requestAnimationFrame(() => this.focusTarget.focus())
    }
  }

  cancel(event) {
    event.preventDefault()
    this.formTarget.classList.add("hidden")
    this.displayTarget.classList.remove("hidden")
  }
}
