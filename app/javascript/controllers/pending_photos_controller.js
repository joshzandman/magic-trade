import { Controller } from "@hotwired/stimulus"

// Client-side photo pick / preview / reorder for NEW listings (no DB record yet).
// Keeps the real FileList on the form input so Save draft / Publish uploads them.
export default class extends Controller {
  static targets = ["input", "list", "name", "button", "item", "dropzone"]
  static values = {
    max: { type: Number, default: 3 }
  }

  connect() {
    this.files = []
    this.draggedItem = null
    this.sync()
  }

  disconnect() {
    this.revokeObjectUrls()
  }

  open(event) {
    event?.preventDefault()
    if (this.slotsRemaining() <= 0) return
    this.inputTarget.click()
  }

  add() {
    this.addFiles(Array.from(this.inputTarget.files || []))
    this.inputTarget.value = ""
  }

  addFiles(picked) {
    if (!picked.length) return

    const slots = this.slotsRemaining()
    picked.slice(0, slots).forEach((file) => {
      if (!file.type.startsWith("image/")) return
      this.files.push(file)
    })
    this.sync()
  }

  isFileDrag(event) {
    return Array.from(event.dataTransfer?.types || []).includes("Files")
  }

  fileDragEnter(event) {
    if (!this.isFileDrag(event)) return
    event.preventDefault()
    this.fileDragDepth = (this.fileDragDepth || 0) + 1
    this.setFileDragover(true)
  }

  fileDragOver(event) {
    if (!this.isFileDrag(event)) return
    event.preventDefault()
    event.dataTransfer.dropEffect = this.slotsRemaining() > 0 ? "copy" : "none"
  }

  fileDragLeave(event) {
    if (!this.isFileDrag(event)) return
    this.fileDragDepth = Math.max((this.fileDragDepth || 1) - 1, 0)
    if (this.fileDragDepth === 0) this.setFileDragover(false)
  }

  dropFiles(event) {
    if (!this.isFileDrag(event)) return
    event.preventDefault()
    this.fileDragDepth = 0
    this.setFileDragover(false)
    this.addFiles(Array.from(event.dataTransfer.files || []))
  }

  setFileDragover(on) {
    this.element.classList.toggle("is-file-dragover", on)
    if (this.hasDropzoneTarget) this.dropzoneTarget.classList.toggle("is-file-dragover", on)
  }

  remove(event) {
    const index = Number(event.currentTarget.dataset.index)
    if (Number.isNaN(index)) return
    this.files.splice(index, 1)
    this.sync()
  }

  dragStart(event) {
    if (this.files.length < 2) {
      event.preventDefault()
      return
    }
    const item = event.currentTarget.closest("[data-pending-photos-target='item']")
    this.draggedItem = item
    this.dragFrom = Number(item?.dataset.index)
    item?.classList.add("opacity-50")
    event.dataTransfer.effectAllowed = "move"
    event.dataTransfer.setData("text/plain", String(this.dragFrom))
  }

  dragOver(event) {
    if (this.isFileDrag(event)) {
      event.preventDefault()
      event.dataTransfer.dropEffect = this.slotsRemaining() > 0 ? "copy" : "none"
      return
    }
    event.preventDefault()
    event.dataTransfer.dropEffect = "move"
    const item = event.currentTarget.closest("[data-pending-photos-target='item']")
    if (!this.draggedItem || !item || item === this.draggedItem) return

    const rect = item.getBoundingClientRect()
    const midY = rect.top + rect.height / 2
    if (event.clientY < midY) {
      item.before(this.draggedItem)
    } else {
      item.after(this.draggedItem)
    }
  }

  drop(event) {
    if (this.isFileDrag(event)) return
    event.preventDefault()
  }

  dragEnd() {
    if (this.draggedItem) {
      this.draggedItem.classList.remove("opacity-50")
    }
    // Rebuild file order from current DOM order
    const ordered = this.itemTargets.map((el) => this.files[Number(el.dataset.index)]).filter(Boolean)
    if (ordered.length === this.files.length) {
      this.files = ordered
    }
    this.draggedItem = null
    this.sync()
  }

  slotsRemaining() {
    return Math.max(this.maxValue - this.files.length, 0)
  }

  sync() {
    this.writeInputFiles()
    this.renderList()
    this.updateStatus()
    this.updateButton()
  }

  writeInputFiles() {
    const dt = new DataTransfer()
    this.files.forEach((file) => dt.items.add(file))
    this.inputTarget.files = dt.files
  }

  renderList() {
    if (!this.hasListTarget) return
    this.revokeObjectUrls()
    this.objectUrls = []

    if (this.files.length === 0) {
      this.listTarget.innerHTML = ""
      this.listTarget.classList.add("hidden")
      return
    }

    this.listTarget.classList.remove("hidden")
    this.listTarget.innerHTML = this.files
      .map((file, index) => this.itemHtml(file, index))
      .join("")
  }

  itemHtml(file, index) {
    const url = URL.createObjectURL(file)
    this.objectUrls.push(url)
    const subtitle = index === 0 ? "Cover image" : "Gallery"
    const showHandle = this.files.length > 1

    return `
      <div class="flex items-center gap-3 rounded-xl border border-ink-100 bg-ink-50/40 p-2 transition"
           data-pending-photos-target="item"
           data-index="${index}"
           data-action="dragover->pending-photos#dragOver drop->pending-photos#drop">
        ${
          showHandle
            ? `<div role="button" tabindex="0"
                 class="inline-flex h-9 w-7 shrink-0 cursor-grab items-center justify-center rounded-md border border-ink-200 bg-white text-ink-400 transition hover:bg-ink-50 hover:text-ink-700 active:cursor-grabbing"
                 draggable="true"
                 data-action="dragstart->pending-photos#dragStart dragend->pending-photos#dragEnd"
                 title="Drag to reorder"
                 aria-label="Drag to reorder photo ${index + 1}">
              <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 20" fill="currentColor" class="h-4 w-4 pointer-events-none" aria-hidden="true">
                <path d="M7 4a1 1 0 11-2 0 1 1 0 012 0zM7 10a1 1 0 11-2 0 1 1 0 012 0zM7 16a1 1 0 11-2 0 1 1 0 012 0zM15 4a1 1 0 11-2 0 1 1 0 012 0zM15 10a1 1 0 11-2 0 1 1 0 012 0zM15 16a1 1 0 11-2 0 1 1 0 012 0z" />
              </svg>
            </div>`
            : ""
        }
        <img src="${url}" alt="" class="h-16 w-16 shrink-0 rounded-lg object-cover bg-ink-100 pointer-events-none" />
        <div class="min-w-0 flex-1">
          <p class="truncate text-sm font-medium text-ink-800">Photo ${index + 1}</p>
          <p class="truncate text-xs text-ink-500">${subtitle} · ${this.escapeHtml(file.name)}</p>
        </div>
        <button type="button"
                class="inline-flex h-9 w-9 shrink-0 cursor-pointer items-center justify-center rounded-lg border border-red-200 bg-white text-red-600 transition hover:bg-red-50"
                data-action="pending-photos#remove"
                data-index="${index}"
                title="Remove photo"
                aria-label="Remove photo ${index + 1}">
          <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 20" fill="currentColor" class="h-4 w-4" aria-hidden="true">
            <path fill-rule="evenodd" d="M8.75 1A2.75 2.75 0 006 3.75v.443c-.795.077-1.584.176-2.365.298a.75.75 0 10.23 1.482l.149-.022.841 10.518A2.75 2.75 0 007.596 19h4.807a2.75 2.75 0 002.742-2.53l.841-10.52.149.023a.75.75 0 00.23-1.482A41.03 41.03 0 0014 4.193v-.443A2.75 2.75 0 0011.25 1h-2.5zM10 4c.84 0 1.673.025 2.5.075V3.75c0-.69-.56-1.25-1.25-1.25h-2.5c-.69 0-1.25.56-1.25 1.25v.325C8.327 4.025 9.16 4 10 4zM8.58 7.72a.75.75 0 00-1.5.06l.3 7.5a.75.75 0 101.5-.06l-.3-7.5zm4.34.06a.75.75 0 10-1.5-.06l-.3 7.5a.75.75 0 101.5.06l.3-7.5z" clip-rule="evenodd" />
          </svg>
        </button>
      </div>
    `
  }

  updateStatus() {
    if (!this.hasNameTarget) return
    if (this.files.length === 0) {
      this.nameTarget.textContent = "No photos yet"
      return
    }
    const more = this.slotsRemaining()
    this.nameTarget.textContent =
      more > 0
        ? `${this.files.length} selected · up to ${more} more`
        : `${this.files.length} selected (max ${this.maxValue})`
  }

  updateButton() {
    if (!this.hasButtonTarget) return
    const full = this.slotsRemaining() <= 0
    this.buttonTarget.disabled = full
    this.buttonTarget.classList.toggle("opacity-50", full)
    this.buttonTarget.classList.toggle("pointer-events-none", full)
    this.buttonTarget.textContent = this.files.length > 0 ? "Add photos" : "Choose photos"
  }

  revokeObjectUrls() {
    ;(this.objectUrls || []).forEach((url) => URL.revokeObjectURL(url))
    this.objectUrls = []
  }

  escapeHtml(value) {
    return String(value)
      .replaceAll("&", "&amp;")
      .replaceAll("<", "&lt;")
      .replaceAll(">", "&gt;")
      .replaceAll('"', "&quot;")
  }
}
