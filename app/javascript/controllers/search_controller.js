import { Controller } from "@hotwired/stimulus"

// Shopify-style predictive search: debounce input, show dropdown, keyboard nav.
export default class extends Controller {
  static targets = ["input", "panel", "form"]
  static values = {
    url: String,
    delay: { type: Number, default: 220 }
  }

  connect() {
    this.timer = null
    this.onDocClick = (event) => {
      if (!this.element.contains(event.target)) this.close()
    }
    document.addEventListener("click", this.onDocClick)
  }

  disconnect() {
    document.removeEventListener("click", this.onDocClick)
    if (this.timer) clearTimeout(this.timer)
  }

  open() {
    this.element.classList.add("search-open")
    this.inputTarget.focus()
    this.maybeSuggest()
  }

  close() {
    this.element.classList.remove("search-open")
    if (this.hasPanelTarget) this.panelTarget.innerHTML = ""
  }

  onInput() {
    if (this.timer) clearTimeout(this.timer)
    this.timer = setTimeout(() => this.maybeSuggest(), this.delayValue)
  }

  onKeydown(event) {
    if (event.key === "Escape") {
      event.preventDefault()
      this.close()
      this.inputTarget.blur()
    }
  }

  async maybeSuggest() {
    const q = this.inputTarget.value.trim()
    if (q.length < 2) {
      if (this.hasPanelTarget) this.panelTarget.innerHTML = ""
      return
    }

    const url = new URL(this.urlValue, window.location.origin)
    url.searchParams.set("q", q)

    try {
      const response = await fetch(url.toString(), {
        headers: { Accept: "text/html", "X-Requested-With": "XMLHttpRequest" }
      })
      if (!response.ok) return
      const html = await response.text()
      if (this.hasPanelTarget) this.panelTarget.innerHTML = html
    } catch (_) {
      // ignore network blips
    }
  }

  submit(event) {
    // allow normal form submit; close panel
    this.close()
  }
}
