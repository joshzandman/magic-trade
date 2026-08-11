import { Controller } from "@hotwired/stimulus"

// Reorder existing photos. Immediate delete is handled via Turbo button_to.
// Arrow buttons are shown only when that move is possible.
export default class extends Controller {
  static targets = ["item", "list"]

  moveUp(event) {
    const item = event.currentTarget.closest("[data-photo-manager-target='item']")
    const prev = item?.previousElementSibling
    if (item && prev) {
      item.parentNode.insertBefore(item, prev)
      this.refreshChrome()
      this.dispatch("order-changed", { bubbles: true })
    }
  }

  moveDown(event) {
    const item = event.currentTarget.closest("[data-photo-manager-target='item']")
    const next = item?.nextElementSibling
    if (item && next) {
      item.parentNode.insertBefore(next, item)
      this.refreshChrome()
      this.dispatch("order-changed", { bubbles: true })
    }
  }

  connect() {
    this.refreshChrome()
    // After turbo-stream replace (photo delete), re-baseline dirty form photo state.
    this.dispatch("updated", { bubbles: true })
  }

  refreshChrome() {
    this.refreshArrows()
    this.refreshLabels()
  }

  refreshArrows() {
    const items = this.itemTargets
    items.forEach((item, index) => {
      const up = item.querySelector("[data-photo-manager-role='up']")
      const down = item.querySelector("[data-photo-manager-role='down']")
      if (up) up.classList.toggle("hidden", index === 0)
      if (down) down.classList.toggle("hidden", index === items.length - 1)
    })
  }

  refreshLabels() {
    this.itemTargets.forEach((item, index) => {
      const title = item.querySelector("[data-photo-label='title']")
      const subtitle = item.querySelector("[data-photo-label='subtitle']")
      if (title) title.textContent = `Photo ${index + 1}`
      if (subtitle) subtitle.textContent = index === 0 ? "Cover image" : "Gallery"
    })
  }
}
