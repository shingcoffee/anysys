import { Controller } from "@hotwired/stimulus"

// The settings menu lives in its own overflow pane. A full visit replaces that
// pane, which would otherwise jump the scrollbar back to the top — most
// noticeable when opening a destination near the bottom, such as Invoices.
// With reveal, a current item (aria-current="page") still outside the pane
// after restoring is centred in it, e.g. on a direct visit to a deep link.
export default class extends Controller {
  static values = { key: String, reveal: Boolean }

  connect() {
    this.restore()
    if (this.revealValue) this.revealCurrent()
    this.boundRemember = () => this.remember()
    this.element.addEventListener("scroll", this.boundRemember, { passive: true })
  }

  disconnect() {
    this.remember()
    this.element.removeEventListener("scroll", this.boundRemember)
  }

  remember() {
    const key = this.storageKey()
    if (!key) return

    sessionStorage.setItem(key, String(this.element.scrollTop))
  }

  restore() {
    const key = this.storageKey()
    if (!key) return

    const saved = sessionStorage.getItem(key)
    const top = Number(saved)
    if (saved == null || !Number.isFinite(top)) return

    this.element.scrollTop = top
  }

  // Scrolls only this pane, never the page around it.
  revealCurrent() {
    const current = this.element.querySelector('[aria-current="page"]')
    if (!current) return

    const pane = this.element.getBoundingClientRect()
    const item = current.getBoundingClientRect()
    if (item.top >= pane.top && item.bottom <= pane.bottom) return

    this.element.scrollTop += item.top - pane.top - (pane.height - item.height) / 2
  }

  storageKey() {
    if (!this.hasKeyValue || this.keyValue === "") return null

    return `sidebar-scroll:${this.keyValue}`
  }
}
