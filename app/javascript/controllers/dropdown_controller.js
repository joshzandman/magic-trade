import { Controller } from "@hotwired/stimulus"

// Click-toggle dropdown. The menu is pinned with position:fixed so it is not
// clipped by overflow-x-auto parents (the mobile header nav).
export default class extends Controller {
  static targets = ["menu", "button"]

  connect() {
    this.open = false
    this.ignoreOutsideUntil = 0
    this.boundReposition = () => {
      if (this.open) this.pinMenu()
    }
  }

  disconnect() {
    window.removeEventListener("resize", this.boundReposition)
    window.removeEventListener("scroll", this.boundReposition, true)
  }

  toggle(event) {
    event.preventDefault()
    event.stopPropagation()
    this.open ? this.hide() : this.show()
  }

  show() {
    this.open = true
    this.ignoreOutsideUntil = Date.now() + 350
    if (this.hasMenuTarget) {
      this.menuTarget.classList.remove("hidden")
      this.pinMenu()
    }
    if (this.hasButtonTarget) {
      this.buttonTarget.setAttribute("aria-expanded", "true")
    }
    window.addEventListener("resize", this.boundReposition)
    window.addEventListener("scroll", this.boundReposition, true)
  }

  hide() {
    this.open = false
    if (this.hasMenuTarget) {
      this.menuTarget.classList.add("hidden")
      this.clearPin()
    }
    if (this.hasButtonTarget) {
      this.buttonTarget.setAttribute("aria-expanded", "false")
    }
    window.removeEventListener("resize", this.boundReposition)
    window.removeEventListener("scroll", this.boundReposition, true)
  }

  hideOnOutside(event) {
    if (!this.open) return
    if (Date.now() < this.ignoreOutsideUntil) return
    if (this.element.contains(event.target) || this.hasMenuTarget && this.menuTarget.contains(event.target)) return
    this.hide()
  }

  hideOnEscape(event) {
    if (event.key === "Escape" && this.open) {
      this.hide()
      if (this.hasButtonTarget) this.buttonTarget.focus()
    }
  }

  pinMenu() {
    if (!this.hasMenuTarget) return

    const menu = this.menuTarget
    const button = this.hasButtonTarget ? this.buttonTarget : this.element
    const rect = button.getBoundingClientRect()
    const pad = 8

    menu.style.position = "fixed"
    menu.style.zIndex = "80"
    menu.style.marginTop = "0"
    menu.style.top = `${rect.bottom + pad}px`
    menu.style.left = `${rect.left}px`
    menu.style.right = "auto"

    const menuRect = menu.getBoundingClientRect()
    if (menuRect.right > window.innerWidth - pad) {
      menu.style.left = "auto"
      menu.style.right = `${pad}px`
    }
    if (menuRect.bottom > window.innerHeight - pad) {
      menu.style.top = `${Math.max(pad, rect.top - menuRect.height - pad)}px`
    }
  }

  clearPin() {
    if (!this.hasMenuTarget) return

    const menu = this.menuTarget
    menu.style.position = ""
    menu.style.zIndex = ""
    menu.style.marginTop = ""
    menu.style.top = ""
    menu.style.left = ""
    menu.style.right = ""
  }
}
