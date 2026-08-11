import { Controller } from "@hotwired/stimulus"

// Keeps only the visible button clickable; updates filename text after pick.
// Enforces max file selection via data-file-upload-max-value.
export default class extends Controller {
  static targets = ["input", "name"]
  static values = {
    max: { type: Number, default: 3 },
    existing: { type: Number, default: 0 }
  }

  open() {
    if (this.slotsRemaining() <= 0) return
    this.inputTarget.click()
  }

  changed() {
    const files = Array.from(this.inputTarget.files || [])
    const slots = this.slotsRemaining()

    if (files.length > slots) {
      // Keep only what fits; rebuild FileList via DataTransfer
      const dt = new DataTransfer()
      files.slice(0, slots).forEach((file) => dt.items.add(file))
      this.inputTarget.files = dt.files
    }

    const selected = Array.from(this.inputTarget.files || [])
    if (selected.length === 0) {
      this.nameTarget.textContent = this.existingValue > 0
        ? `${this.existingValue} on file — add more optional`
        : "No file chosen"
      return
    }

    if (selected.length === 1) {
      this.nameTarget.textContent = selected[0].name
    } else {
      this.nameTarget.textContent = `${selected.length} files selected`
    }
  }

  slotsRemaining() {
    return Math.max(this.maxValue - this.existingValue, 0)
  }
}
