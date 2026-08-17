import { Controller } from "@hotwired/stimulus"

// Copies a URL to the clipboard and briefly updates button label.
export default class extends Controller {
  static values = {
    text: String,
    successLabel: { type: String, default: "Link copied" }
  }
  static targets = ["label", "idle", "done"]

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
    this.element.setAttribute("aria-live", "polite")
    const originalAria = this.element.getAttribute("aria-label")
    if (originalAria) this.element.setAttribute("aria-label", this.successLabelValue)
    if (this.hasLabelTarget) {
      this.originalLabel = this.labelTarget.textContent
      this.labelTarget.textContent = this.successLabelValue
    }
    if (this.hasIdleTarget) this.idleTarget.classList.add("hidden")
    if (this.hasDoneTarget) this.doneTarget.classList.remove("hidden")

    clearTimeout(this.resetTimer)
    this.resetTimer = setTimeout(() => {
      if (originalAria) this.element.setAttribute("aria-label", originalAria)
      if (this.hasLabelTarget && this.originalLabel != null) {
        this.labelTarget.textContent = this.originalLabel
      }
      if (this.hasIdleTarget) this.idleTarget.classList.remove("hidden")
      if (this.hasDoneTarget) this.doneTarget.classList.add("hidden")
    }, 2000)
  }

  disconnect() {
    clearTimeout(this.resetTimer)
  }
}
