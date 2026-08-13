import { Controller } from "@hotwired/stimulus"

// Updates the checkout total when the buyer picks USA or Canada shipping.
export default class extends Controller {
  static targets = ["total"]
  static values = {
    item: { type: Number, default: 0 },
    us: { type: Number, default: 0 },
    ca: { type: Number, default: 0 }
  }

  connect() {
    this.sync()
  }

  sync() {
    if (!this.hasTotalTarget) return

    const selected = this.element.querySelector("input[name='ship_to']:checked")
    const country = selected?.value === "CA" ? "CA" : "US"
    const shipping = country === "CA" ? this.caValue : this.usValue
    const total = (this.itemValue + shipping) / 100
    this.totalTarget.textContent = total.toFixed(2)
  }
}
