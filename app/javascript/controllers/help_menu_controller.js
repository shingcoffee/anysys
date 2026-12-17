import { Controller } from "@hotwired/stimulus"
import { announceTopbarMenuOpen, onPeerTopbarMenuOpen, TOPBAR_MENU_OPEN } from "controllers/shared/topbar_menu"

// Top-bar Help dropdown. The contact-support dialog is help-compose's job.
export default class extends Controller {
  static targets = ["panel", "trigger"]

  connect() {
    this.boundOutside = (e) => { if (!this.element.contains(e.target)) this.close() }
    this.boundKey = (e) => { if (e.key === "Escape") this.close() }
    this.boundPeerOpen = onPeerTopbarMenuOpen(this.element, () => this.close())
    document.addEventListener("click", this.boundOutside)
    document.addEventListener("keydown", this.boundKey)
  }

  disconnect() {
    document.removeEventListener("click", this.boundOutside)
    document.removeEventListener("keydown", this.boundKey)
    document.removeEventListener(TOPBAR_MENU_OPEN, this.boundPeerOpen)
  }

  toggle(event) {
    event.stopPropagation()
    const willOpen = this.panelTarget.classList.contains("hidden")
    if (willOpen) announceTopbarMenuOpen(this.element)
    this.panelTarget.classList.toggle("hidden", !willOpen)
    this.triggerTarget.setAttribute("aria-expanded", String(willOpen))
  }

  close() {
    this.panelTarget.classList.add("hidden")
    this.triggerTarget.setAttribute("aria-expanded", "false")
  }
}
