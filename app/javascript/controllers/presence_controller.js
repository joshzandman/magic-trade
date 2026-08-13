import { Controller } from "@hotwired/stimulus"

// Signed-in heartbeat so admin Live can show who's on the site.
export default class extends Controller {
  static values = {
    url: String,
    interval: { type: Number, default: 15000 }
  }

  connect() {
    this.ping()
    this.timer = setInterval(() => this.ping(), this.intervalValue)
  }

  disconnect() {
    if (this.timer) clearInterval(this.timer)
  }

  ping() {
    if (document.hidden || !this.hasUrlValue) return

    const token = document.querySelector('meta[name="csrf-token"]')?.content
    fetch(this.urlValue, {
      method: "POST",
      headers: {
        "X-CSRF-Token": token,
        "Content-Type": "application/json",
        Accept: "application/json"
      },
      body: JSON.stringify({ path: window.location.pathname }),
      credentials: "same-origin"
    }).catch(() => {})
  }
}
