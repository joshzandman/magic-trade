import { Controller } from "@hotwired/stimulus"

// File picker / dropzone for listing photos on EDIT.
// When formId is set, selecting or dropping files submits that (external) multipart
// form via Turbo so the photos panel replaces without saving listing fields.
export default class extends Controller {
  static targets = ["input", "name", "button", "dropzone"]
  static values = {
    max: { type: Number, default: 3 },
    existing: { type: Number, default: 0 },
    formId: { type: String, default: "" }
  }

  open(event) {
    event?.preventDefault()
    if (this.slotsRemaining() <= 0 || this.uploading) return
    this.inputTarget.click()
  }

  addFiles(picked) {
    if (this.uploading) return

    const images = picked.filter((file) => file.type.startsWith("image/"))
    if (!images.length) return

    const slots = this.slotsRemaining()
    if (slots <= 0) {
      this.setStatus(this.existingValue > 0 ? `${this.existingValue} on file` : "No file chosen")
      return
    }

    const dt = new DataTransfer()
    images.slice(0, slots).forEach((file) => dt.items.add(file))
    this.inputTarget.files = dt.files
    this.changed()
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
    event.dataTransfer.dropEffect = this.slotsRemaining() > 0 && !this.uploading ? "copy" : "none"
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

  changed() {
    const files = Array.from(this.inputTarget.files || [])
    if (files.length === 0) return

    const slots = this.slotsRemaining()
    let selected = files

    if (slots <= 0) {
      this.setStatus(this.existingValue > 0 ? `${this.existingValue} on file` : "No file chosen")
      this.inputTarget.value = ""
      return
    }

    if (selected.length > slots) {
      const dt = new DataTransfer()
      selected.slice(0, slots).forEach((file) => dt.items.add(file))
      this.inputTarget.files = dt.files
      selected = Array.from(this.inputTarget.files)
    }

    if (this.formIdValue) {
      this.submitUploadForm(selected)
      return
    }

    // Fallback (non-persisted / legacy): keep files on the input for form submit
    this.setStatus(
      selected.length === 1 ? selected[0].name : `${selected.length} files selected`
    )
  }

  submitUploadForm(selected) {
    const form = document.getElementById(this.formIdValue)
    if (!form) {
      this.setStatus("Upload form missing — reload the page")
      return
    }

    this.uploading = true
    this.setBusy(true)
    this.setStatus(selected.length === 1 ? "Uploading…" : `Uploading ${selected.length} photos…`)

    // Turbo handles the turbo-stream response and replaces #listing_photos_panel.
    // Reset busy state after a short delay; panel replace disconnects this controller.
    form.requestSubmit()

    window.setTimeout(() => {
      this.uploading = false
      this.setBusy(false)
    }, 1500)
  }

  setBusy(busy) {
    if (this.hasButtonTarget) {
      this.buttonTarget.disabled = busy
      this.buttonTarget.classList.toggle("opacity-50", busy)
      this.buttonTarget.classList.toggle("pointer-events-none", busy)
    }
  }

  setStatus(text) {
    if (this.hasNameTarget) this.nameTarget.textContent = text
  }

  slotsRemaining() {
    return Math.max(this.maxValue - this.existingValue, 0)
  }
}
