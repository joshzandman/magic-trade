import { Controller } from "@hotwired/stimulus"

const STORAGE_KEY = "supportWidgetOpen"

// Progressive enhancement on a native <details> FAB. Open/close works without JS.
export default class extends Controller {
  static targets = ["panel", "button", "input"]
  static values = { readUrl: String }

  connect() {
    if (sessionStorage.getItem(STORAGE_KEY) === "1" || this.shouldAutoOpen()) {
      this.element.open = true
      this.markRead()
      this.focusInput()
      this.scrollToLatest()
    }
  }

  toggled() {
    if (this.element.open) {
      sessionStorage.setItem(STORAGE_KEY, "1")
      this.markRead()
      this.focusInput()
      this.scrollToLatest()
    } else {
      sessionStorage.removeItem(STORAGE_KEY)
    }
  }

  close(event) {
    event?.preventDefault()
    event?.stopPropagation()
    this.element.open = false
  }

  hideOnOutside(event) {
    if (!this.element.open) return
    if (this.element.contains(event.target)) return
    this.element.open = false
  }

  hideOnEscape(event) {
    if (event.key === "Escape" && this.element.open) {
      event.preventDefault()
      this.element.open = false
    }
  }

  shouldAutoOpen() {
    try {
      const params = new URLSearchParams(window.location.search)
      return params.has("support") || window.location.hash === "#support"
    } catch {
      return false
    }
  }

  focusInput() {
    requestAnimationFrame(() => {
      if (this.hasInputTarget) this.inputTarget.focus()
    })
  }

  scrollToLatest() {
    const el = this.element.querySelector("[data-chat-scroll-target='container']")
    if (!el) return

    const run = () => {
      el.scrollTop = el.scrollHeight
    }
    requestAnimationFrame(() => {
      run()
      requestAnimationFrame(run)
    })
  }

  markRead() {
    if (!this.hasReadUrlValue || !this.readUrlValue) return

    const csrf = document.querySelector('meta[name="csrf-token"]')?.content
    fetch(this.readUrlValue, {
      method: "POST",
      headers: {
        Accept: "text/vnd.turbo-stream.html, application/json",
        "X-CSRF-Token": csrf || "",
        "X-Requested-With": "XMLHttpRequest"
      },
      credentials: "same-origin"
    }).then((response) => {
      if (!response.ok) return
      const contentType = response.headers.get("content-type") || ""
      if (contentType.includes("turbo-stream")) return response.text().then((html) => {
        if (html && window.Turbo) window.Turbo.renderStreamMessage(html)
      })
    }).catch(() => {})
  }
}
