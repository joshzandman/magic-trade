import { Controller } from "@hotwired/stimulus"
import { createPhotoSortable } from "photo_sortable"

// Reorder existing photos by dragging the whole image. Delete is Turbo.
export default class extends Controller {
  static targets = ["item", "list"]

  connect() {
    this.refreshLabels()
    // After turbo-stream replace (photo delete), re-baseline dirty form photo state.
    this.dispatch("updated", { bubbles: true })
    this.bindSortable()
  }

  disconnect() {
    this.sortable?.destroy()
    this.sortable = null
  }

  bindSortable() {
    this.sortable?.destroy()
    if (!this.hasListTarget) return

    const canSort = this.itemTargets.length > 1
    this.listTarget.classList.toggle("is-sortable", canSort)
    this.sortable = createPhotoSortable(this.listTarget, {
      disabled: !canSort,
      onEnd: () => {
        this.refreshLabels()
        this.dispatch("order-changed", { bubbles: true })
      }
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
