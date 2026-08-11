import { Controller } from "@hotwired/stimulus"

// Keeps the message list scrolled to the latest message.
export default class extends Controller {
  static targets = ["container", "message"]

  connect() {
    this.scrollToBottom()
  }

  messageTargetConnected() {
    this.scrollToBottom()
  }

  scrollToBottom() {
    const el = this.hasContainerTarget ? this.containerTarget : this.element
    requestAnimationFrame(() => {
      el.scrollTop = el.scrollHeight
    })
  }
}
