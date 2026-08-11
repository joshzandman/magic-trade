import { Controller } from "@hotwired/stimulus"

// Aligns bubbles after Turbo Stream broadcasts (server partial can't know each viewer).
export default class extends Controller {
  static values = { senderId: Number }

  connect() {
    this.apply()
  }

  apply() {
    const meta = document.querySelector('meta[name="current-user-id"]')
    const currentId = meta ? Number(meta.content) : null
    const mine = currentId != null && currentId === this.senderIdValue

    this.element.classList.toggle("justify-end", mine)
    this.element.classList.toggle("justify-start", !mine)

    const bubble = this.element.querySelector("[data-chat-bubble]")
    const name = this.element.querySelector("[data-chat-bubble-name]")
    const time = this.element.querySelector("[data-chat-bubble-time]")

    if (bubble) {
      bubble.classList.toggle("rounded-br-md", mine)
      bubble.classList.toggle("rounded-bl-md", !mine)
      bubble.classList.toggle("bg-ink-900", mine)
      bubble.classList.toggle("text-cream-50", mine)
      bubble.classList.toggle("border", !mine)
      bubble.classList.toggle("border-ink-200", !mine)
      bubble.classList.toggle("bg-white", !mine)
      bubble.classList.toggle("text-ink-900", !mine)
      bubble.classList.add("rounded-2xl")
    }

    if (name) {
      name.classList.toggle("hidden", mine)
    }

    if (time) {
      time.classList.toggle("text-right", mine)
      time.classList.toggle("text-left", !mine)
    }
  }
}
