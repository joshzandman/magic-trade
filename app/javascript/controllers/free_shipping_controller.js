import { Controller } from "@hotwired/stimulus"

// Checking Free shipping clears the fee and greys the field.
export default class extends Controller {
  static targets = ["checkbox", "fee", "hint"]

  connect() {
    this.sync()
  }

  toggle() {
    this.sync()
  }

  sync() {
    const free = this.hasCheckboxTarget && this.checkboxTarget.checked

    if (this.hasFeeTarget) {
      this.feeTarget.disabled = free
      this.feeTarget.classList.toggle("opacity-50", free)
      if (free) this.feeTarget.value = ""
    }

    if (this.hasHintTarget) {
      this.hintTarget.textContent = free
        ? "Buyers see Free shipping and aren’t charged extra."
        : "Optional. Added to the buyer’s total. Leave blank for pickup or to arrange later."
    }
  }
}
