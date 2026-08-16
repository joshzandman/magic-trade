import { Controller } from "@hotwired/stimulus"

// Text money inputs (so the page still scrolls). Only digits and one decimal.
export default class extends Controller {
  connect() {
    this.beforeInput = this.beforeInput.bind(this)
    this.sanitize = this.sanitize.bind(this)
    this.element.addEventListener("beforeinput", this.beforeInput)
    this.element.addEventListener("input", this.sanitize)
  }

  disconnect() {
    this.element.removeEventListener("beforeinput", this.beforeInput)
    this.element.removeEventListener("input", this.sanitize)
  }

  beforeInput(event) {
    if (event.inputType?.startsWith("delete") || event.inputType === "historyUndo") return
    if (event.data == null) return
    if (!/^[0-9.]+$/.test(event.data)) event.preventDefault()
  }

  sanitize() {
    const next = this.cleaned(this.element.value)
    if (this.element.value === next) return
    this.element.value = next
  }

  cleaned(value) {
    let out = ""
    let seenDot = false
    for (const ch of String(value)) {
      if (ch >= "0" && ch <= "9") {
        out += ch
      } else if (ch === "." && !seenDot) {
        out += "."
        seenDot = true
      }
    }
    const [whole, frac] = out.split(".")
    return frac == null ? out : `${whole}.${frac.slice(0, 2)}`
  }
}
