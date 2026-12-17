import { Controller } from "@hotwired/stimulus"

// Keeps a horizontal menu on one row: trailing destinations that do not fit
// move into a "More" menu.
//
// Targets:
//   - item:         each top-level destination, in display order
//   - overflowItem: the matching More-menu entry for each item, same order
//   - more:         the More menu <details>, hidden while everything fits
//
// The More <summary> gets aria-current="page" when the current page's entry is in it.
export default class extends Controller {
  static targets = ["item", "overflowItem", "more"]

  connect() {
    this.layout = this.layout.bind(this)
    this.resizeObserver = new ResizeObserver(this.layout)
    this.resizeObserver.observe(this.element)
    // Labels change width once the web font replaces the fallback.
    document.fonts?.ready.then(this.layout)
    this.layout()
  }

  disconnect() {
    this.resizeObserver.disconnect()
  }

  layout() {
    // Measure with everything shown; hiding happens before the next paint.
    this.itemTargets.forEach((item) => { item.hidden = false })
    this.moreTarget.hidden = false

    const available = this.element.getBoundingClientRect().width
    const widths = this.itemTargets.map((item) => item.getBoundingClientRect().width)
    let fitting = widths.length
    if (widths.reduce((sum, width) => sum + width, 0) > available) {
      let used = this.moreTarget.getBoundingClientRect().width
      fitting = widths.findIndex((width) => (used += width) > available)
    }

    this.itemTargets.forEach((item, index) => { item.hidden = index >= fitting })
    this.overflowItemTargets.forEach((entry, index) => { entry.hidden = index < fitting })
    this.moreTarget.hidden = fitting === widths.length
    // A popup whose tab was just hidden must not stay open and listening.
    this.element.querySelectorAll("[hidden] details[open], details[hidden][open]").forEach((details) => { details.open = false })

    const summary = this.moreTarget.querySelector("summary")
    if (this.overflowItemTargets.some((entry) => !entry.hidden && entry.querySelector("[aria-current='page']"))) {
      summary.setAttribute("aria-current", "page")
    } else {
      summary.removeAttribute("aria-current")
    }
  }
}
