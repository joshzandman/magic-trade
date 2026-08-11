import { Controller } from "@hotwired/stimulus"

// Enter sends; Shift+Enter inserts a newline. Clears after successful turbo submit.
export default class extends Controller {
  static targets = ["input"]

  keydown(event) {
    if (event.key === "Enter" && !event.shiftKey) {
      event.preventDefault()
      this.element.requestSubmit()
    }
  }

  reset(event) {
    if (event.detail?.success === false) return
    if (this.hasInputTarget) {
      this.inputTarget.value = ""
      this.inputTarget.focus()
    }
  }
}
