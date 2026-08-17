import { Controller } from "@hotwired/stimulus"

// First Buy click reveals the ship-to form; the next click submits to PayPal.
export default class extends Controller {
  static targets = ["panel", "start", "pay"]

  reveal(event) {
    event.preventDefault()
    if (this.panelTarget.classList.contains("is-open")) return

    this.panelTarget.classList.remove("hidden")
    this.startTarget.classList.add("hidden")
    this.payTarget.classList.remove("hidden")

    const reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches
    if (reduceMotion) {
      this.panelTarget.classList.add("is-open")
      this.#focusFirst()
      return
    }

    // Paint the collapsed state first so the height/fade transition can run.
    requestAnimationFrame(() => {
      this.panelTarget.classList.add("is-open")
    })

    this.panelTarget.addEventListener("transitionend", (event) => {
      if (event.target !== this.panelTarget) return
      this.#focusFirst()
    }, { once: true })
  }

  #focusFirst() {
    this.panelTarget.querySelector("input,select,textarea")?.focus({ preventScroll: true })
  }
}
