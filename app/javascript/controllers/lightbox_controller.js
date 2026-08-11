import { Controller } from "@hotwired/stimulus"

// Simple full-screen image viewer with prev/next and keyboard support.
export default class extends Controller {
  static targets = ["dialog", "image", "counter", "prev", "next"]
  static values = { index: { type: Number, default: 0 } }

  connect() {
    this.sources = []
    this.boundKeydown = this.keydown.bind(this)
  }

  disconnect() {
    document.removeEventListener("keydown", this.boundKeydown)
  }

  open(event) {
    const button = event.currentTarget
    this.sources = JSON.parse(this.element.dataset.lightboxImages || "[]")
    this.indexValue = Number(button.dataset.lightboxIndex || 0)
    this.render()
    this.dialogTarget.classList.remove("hidden")
    this.dialogTarget.classList.add("flex")
    document.body.classList.add("overflow-hidden")
    document.addEventListener("keydown", this.boundKeydown)
  }

  close() {
    this.dialogTarget.classList.add("hidden")
    this.dialogTarget.classList.remove("flex")
    document.body.classList.remove("overflow-hidden")
    document.removeEventListener("keydown", this.boundKeydown)
  }

  backdrop(event) {
    if (event.target === this.dialogTarget) this.close()
  }

  previous(event) {
    event?.stopPropagation()
    if (this.sources.length < 2) return
    this.indexValue = (this.indexValue - 1 + this.sources.length) % this.sources.length
    this.render()
  }

  next(event) {
    event?.stopPropagation()
    if (this.sources.length < 2) return
    this.indexValue = (this.indexValue + 1) % this.sources.length
    this.render()
  }

  keydown(event) {
    if (event.key === "Escape") this.close()
    if (event.key === "ArrowLeft") this.previous()
    if (event.key === "ArrowRight") this.next()
  }

  render() {
    const src = this.sources[this.indexValue]
    if (!src) return
    this.imageTarget.src = src
    if (this.hasCounterTarget) {
      this.counterTarget.textContent = `${this.indexValue + 1} / ${this.sources.length}`
    }
    const multi = this.sources.length > 1
    if (this.hasPrevTarget) this.prevTarget.classList.toggle("hidden", !multi)
    if (this.hasNextTarget) this.nextTarget.classList.toggle("hidden", !multi)
  }
}
