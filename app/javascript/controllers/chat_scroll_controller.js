import { Controller } from "@hotwired/stimulus"

// Keeps the message list scrolled to the latest message.
export default class extends Controller {
  static targets = ["container", "message"]

  connect() {
    this.boundOnDetailsToggle = () => {
      if (this.detailsElement?.open) this.scrollToBottom()
    }
    this.detailsElement = this.element.closest("details")
    this.detailsElement?.addEventListener("toggle", this.boundOnDetailsToggle)
    this.scrollToBottom()
  }

  disconnect() {
    this.detailsElement?.removeEventListener("toggle", this.boundOnDetailsToggle)
  }

  messageTargetConnected(el) {
    this.dedupe(el)
    this.scrollToBottom()
  }

  dedupe(el) {
    const id = el.dataset.messageId
    if (!id) return

    const scope = this.hasContainerTarget ? this.containerTarget : this.element
    const nodes = scope.querySelectorAll(`[data-message-id="${CSS.escape(id)}"]`)
    nodes.forEach((node, index) => {
      if (index > 0) node.remove()
    })
  }

  scrollToBottom() {
    const el = this.hasContainerTarget ? this.containerTarget : this.element
    const run = () => {
      el.scrollTop = el.scrollHeight
    }
    // Hidden <details> panels have no height until the next frames after open.
    requestAnimationFrame(() => {
      run()
      requestAnimationFrame(run)
    })
  }
}
