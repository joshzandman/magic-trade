import { Controller } from "@hotwired/stimulus"

// Greys out Publish when the edit form is unchanged.
// Shows ToS on new listings, or on edits only if terms were never accepted
// and title/description change.
// Immediate photo upload/delete marks the form dirty so Publish stays usable.
export default class extends Controller {
  static targets = ["publish", "tosSection", "tosCheckbox"]
  static values = {
    track: { type: Boolean, default: false },
    gate: { type: Boolean, default: false }
  }

  connect() {
    this.photosDirty = false
    this.photosReady = false

    if (this.trackValue) {
      this.baselineFields = this.fieldSignature()
      this.baselineTitle = this.titleValue()
      this.baselineDescription = this.descriptionValue()
      this.baselineOrder = this.photosOrderSignature()
    }

    this.onChange = () => this.sync()
    this.element.addEventListener("input", this.onChange)
    this.element.addEventListener("change", this.onChange)

    this.sync()
  }

  disconnect() {
    this.element.removeEventListener("input", this.onChange)
    this.element.removeEventListener("change", this.onChange)
  }

  // Fired after turbo replaces the photos panel (immediate upload/delete).
  // The first event is photo-manager connecting on page load — ignore that.
  photosUpdated() {
    if (!this.trackValue) return
    this.baselineOrder = this.photosOrderSignature()
    if (!this.photosReady) {
      this.photosReady = true
      this.sync()
      return
    }
    this.photosDirty = true
    this.sync()
  }

  // Fired when drag-and-drop rearranges photos (order is only saved on form submit).
  orderChanged() {
    this.sync()
  }

  sync() {
    this.syncTosVisibility()
    this.syncPublishButton()
  }

  syncTosVisibility() {
    if (!this.hasTosSectionTarget) return

    // New listings always show ToS. Edits only when title/description change.
    const show = !this.trackValue || this.contentChanged()
    this.tosSectionTarget.classList.toggle("hidden", !show)

    if (this.hasTosCheckboxTarget) {
      this.tosCheckboxTarget.disabled = !show
      if (!show) {
        this.tosCheckboxTarget.checked = false
        this.tosCheckboxTarget.required = false
      } else {
        this.tosCheckboxTarget.required = true
      }
    }
  }

  syncPublishButton() {
    if (!this.hasPublishTarget || !this.gateValue) return

    const dirty =
      this.photosDirty ||
      this.fieldSignature() !== this.baselineFields ||
      this.photosOrderSignature() !== this.baselineOrder

    this.publishTarget.disabled = !dirty
    this.publishTarget.classList.toggle("opacity-50", !dirty)
    this.publishTarget.classList.toggle("pointer-events-none", !dirty)
    this.publishTarget.classList.toggle("cursor-not-allowed", !dirty)
    this.publishTarget.setAttribute("aria-disabled", dirty ? "false" : "true")
  }

  contentChanged() {
    return this.titleValue() !== this.baselineTitle || this.descriptionValue() !== this.baselineDescription
  }

  titleValue() {
    return this.element.querySelector('[name="listing[title]"]')?.value ?? ""
  }

  descriptionValue() {
    return this.element.querySelector('[name="listing[description]"]')?.value ?? ""
  }

  fieldSignature() {
    const data = new FormData(this.element)
    const keys = [
      "listing[title]",
      "listing[created_by]",
      "listing[description]",
      "listing[demo_video_url]",
      "listing[condition]",
      "listing[includes_instructions]",
      "listing[price_dollars]",
      "listing[shipping_dollars]",
      "listing[offer_min_dollars]"
    ]
    const offers = this.element.querySelector('[name="listing[offers_enabled]"][type="checkbox"]')
    const offersValue = offers?.checked ? "1" : "0"
    const freeShipping = this.element.querySelector('[name="listing[free_shipping]"][type="checkbox"]')
    const freeShippingValue = freeShipping?.checked ? "1" : "0"
    return keys.map((key) => `${key}=${data.get(key) ?? ""}`).join("&") + `&offers=${offersValue}&freeShipping=${freeShippingValue}`
  }

  photosOrderSignature() {
    return Array.from(this.element.querySelectorAll('input[name="listing[photos_order][]"]'))
      .map((input) => input.value)
      .join(",")
  }
}
