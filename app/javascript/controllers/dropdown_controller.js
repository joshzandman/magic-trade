import { Controller } from "@hotwired/stimulus"

// Simple click-toggle dropdown with outside-click and Escape close.
export default class extends Controller {
  static targets = ["menu", "button"]

  connect() {
    this.open = false
  }

  toggle(event) {
    event.preventDefault()
    event.stopPropagation()
    this.open ? this.hide() : this.show()
  }

  show() {
    this.open = true
    if (this.hasMenuTarget) {
      this.menuTarget.classList.remove("hidden")
    }
    if (this.hasButtonTarget) {
      this.buttonTarget.setAttribute("aria-expanded", "true")
    }
  }

  hide() {
    this.open = false
    if (this.hasMenuTarget) {
      this.menuTarget.classList.add("hidden")
    }
    if (this.hasButtonTarget) {
      this.buttonTarget.setAttribute("aria-expanded", "false")
    }
  }

  hideOnOutside(event) {
    if (!this.open) return
    if (this.element.contains(event.target)) return
    this.hide()
  }

  hideOnEscape(event) {
    if (event.key === "Escape" && this.open) {
      this.hide()
      if (this.hasButtonTarget) this.buttonTarget.focus()
    }
  }
}
