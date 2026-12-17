import { Controller } from "@hotwired/stimulus"

const SCROLL_LOCK = "overflow-hidden"
export const OPEN_EVENT = "help-compose:open"

// Contact-support dialog. Opened by help-compose-launcher via OPEN_EVENT on window.
export default class extends Controller {
  disconnect() {
    this.unlockScroll()
  }

  open(event) {
    this.returnFocus = event.detail?.returnFocus ?? null
    this.element.classList.remove("hidden")
    this.lockScroll()
    this.element.querySelector("input:not([type='hidden']):not([type='file']), textarea")?.focus()
  }

  close() {
    if (this.element.classList.contains("hidden")) return
    this.element.classList.add("hidden")
    this.reset()
    this.unlockScroll()
    this.returnFocus?.focus()
    this.returnFocus = null
  }

  closeOnEscape(event) {
    if (event.key === "Escape") this.close()
  }

  reset() {
    this.element.querySelectorAll("form").forEach((form) => form.reset())
    this.element.querySelectorAll("[data-help-attachments-target='list']").forEach((el) => { el.replaceChildren() })
    this.element.querySelectorAll("[data-help-attachments-target='error']").forEach((el) => {
      el.textContent = ""
      el.classList.add("hidden")
    })
    this.element.querySelectorAll("[data-help-attachments-target='submit']").forEach((el) => { el.disabled = false })
  }

  lockScroll() {
    document.documentElement.classList.add(SCROLL_LOCK)
  }

  unlockScroll() {
    document.documentElement.classList.remove(SCROLL_LOCK)
  }
}
