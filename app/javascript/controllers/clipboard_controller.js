import { Controller } from "@hotwired/stimulus"

// Copies a URL to the clipboard and briefly updates button label.
export default class extends Controller {
  static values = {
    text: String,
    successLabel: { type: String, default: "Link copied" }
  }
  static targets = ["label"]

  async copy(event) {
    event.preventDefault()
    const value = this.textValue || window.location.href

    try {
      if (navigator.clipboard?.writeText) {
        await navigator.clipboard.writeText(value)
      } else {
        this.fallbackCopy(value)
      }
      this.flashSuccess()
    } catch (_error) {
      try {
        this.fallbackCopy(value)
        this.flashSuccess()
      } catch (_fallbackError) {
        // Last resort: select nothing; avoid noisy alerts.
      }
    }
  }

  fallbackCopy(value) {
    const input = document.createElement("textarea")
    input.value = value
    input.setAttribute("readonly", "")
    input.style.position = "fixed"
    input.style.opacity = "0"
    document.body.appendChild(input)
    input.select()
    document.execCommand("copy")
    document.body.removeChild(input)
  }

  flashSuccess() {
    if (!this.hasLabelTarget) return

    const original = this.labelTarget.textContent
    this.labelTarget.textContent = this.successLabelValue
    this.element.setAttribute("aria-live", "polite")

    clearTimeout(this.resetTimer)
    this.resetTimer = setTimeout(() => {
      this.labelTarget.textContent = original
    }, 2000)
  }

  disconnect() {
    clearTimeout(this.resetTimer)
  }
}
