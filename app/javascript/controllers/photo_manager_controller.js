import { Controller } from "@hotwired/stimulus"

// Reorder existing photos via drag-and-drop. Immediate delete is handled via Turbo.
export default class extends Controller {
  static targets = ["item", "list"]

  connect() {
    this.draggedItem = null
    this.refreshLabels()
    // After turbo-stream replace (photo delete), re-baseline dirty form photo state.
    this.dispatch("updated", { bubbles: true })
  }

  dragStart(event) {
    const item = event.currentTarget.closest("[data-photo-manager-target='item']")
    if (!item || this.itemTargets.length < 2) {
      event.preventDefault()
      return
    }

    this.draggedItem = item
    item.classList.add("opacity-50", "scale-[0.98]")
    event.dataTransfer.effectAllowed = "move"
    event.dataTransfer.setData("text/plain", item.id || "photo")

    // Improve drag ghost a bit when dragging from the handle.
    if (event.dataTransfer.setDragImage) {
      event.dataTransfer.setDragImage(item, 24, 24)
    }
  }

  isFileDrag(event) {
    return Array.from(event.dataTransfer?.types || []).includes("Files")
  }

  dragOver(event) {
    // Let OS file drops bubble to file-upload instead of stealing them as a reorder.
    if (this.isFileDrag(event)) return

    event.preventDefault()
    event.dataTransfer.dropEffect = "move"

    const item = event.currentTarget.closest("[data-photo-manager-target='item']")
    if (!this.draggedItem || !item || item === this.draggedItem) return

    const rect = item.getBoundingClientRect()
    const midY = rect.top + rect.height / 2
    if (event.clientY < midY) {
      item.before(this.draggedItem)
    } else {
      item.after(this.draggedItem)
    }

    this.refreshLabels()
  }

  drop(event) {
    if (this.isFileDrag(event)) return
    event.preventDefault()
  }

  dragEnd() {
    if (this.draggedItem) {
      this.draggedItem.classList.remove("opacity-50", "scale-[0.98]")
    }
    this.draggedItem = null
    this.refreshLabels()
    this.dispatch("order-changed", { bubbles: true })
  }

  // Prevent drag from starting on delete / other interactive controls.
  ignoreDrag(event) {
    event.preventDefault()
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
