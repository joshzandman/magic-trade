import { Controller } from "@hotwired/stimulus"

// Disables submit until a field differs from its saved value.
export default class extends Controller {
  static targets = ["submit"]

  connect() {
    this.baselines = new Map()
    this.fields().forEach((el) => {
      const attr = el.dataset.dirtyFormBaseline
      this.baselines.set(el, attr !== undefined ? attr : this.fieldValue(el))
    })

    this.onInput = () => this.sync()
    this.element.addEventListener("input", this.onInput)
    this.element.addEventListener("change", this.onInput)
    this.element.addEventListener("submit", this.onSubmit)
    this.sync()
  }

  disconnect() {
    this.element.removeEventListener("input", this.onInput)
    this.element.removeEventListener("change", this.onInput)
    this.element.removeEventListener("submit", this.onSubmit)
  }

  revert() {
    this.fields().forEach((el) => {
      const baseline = this.baselines.get(el) ?? ""
      if (el.type === "checkbox" || el.type === "radio") {
        el.checked = this.checkedValue(el) === baseline
      } else {
        el.value = baseline
      }
    })
    this.sync()
  }

  onSubmit = (event) => {
    if (!this.isDirty()) event.preventDefault()
  }

  sync() {
    const dirty = this.isDirty()
    this.submitTargets.forEach((button) => {
      button.disabled = !dirty
    })
  }

  isDirty() {
    return this.fields().some((el) => this.fieldValue(el) !== (this.baselines.get(el) ?? ""))
  }

  fields() {
    return Array.from(this.element.elements).filter((el) => {
      if (!el.name || el.disabled) return false
      if (el.type === "submit" || el.type === "button" || el.type === "reset") return false
      if (el.name === "authenticity_token" || el.name === "_method") return false
      return true
    })
  }

  fieldValue(el) {
    if (el.type === "checkbox" || el.type === "radio") {
      return el.checked ? this.checkedValue(el) : ""
    }
    return el.value ?? ""
  }

  checkedValue(el) {
    return el.value || "1"
  }
}
