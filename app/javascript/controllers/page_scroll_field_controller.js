import { Controller } from "@hotwired/stimulus"

// Wheel/trackpad over a focused field scrolls the page, not the field.
export default class extends Controller {
  connect() {
    this.onWheel = this.onWheel.bind(this)
    this.element.addEventListener("wheel", this.onWheel, { passive: false })
  }

  disconnect() {
    this.element.removeEventListener("wheel", this.onWheel)
  }

  onWheel(event) {
    if (event.ctrlKey) return

    event.preventDefault()
    window.scrollBy({
      top: event.deltaY,
      left: event.deltaX,
      behavior: "instant"
    })
  }
}
