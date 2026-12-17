import { Controller } from "@hotwired/stimulus"
import { OPEN_EVENT } from "controllers/help_compose_controller"

// Opens the top-bar contact-support dialog from anywhere on the page.
export default class extends Controller {
  static values = { returnFocus: String }

  open(event) {
    event.preventDefault()
    event.stopPropagation()
    const returnFocus = (this.returnFocusValue && document.querySelector(this.returnFocusValue)) || this.element
    window.dispatchEvent(new CustomEvent(OPEN_EVENT, { detail: { returnFocus } }))
  }
}
