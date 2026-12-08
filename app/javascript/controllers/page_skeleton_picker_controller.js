import { Controller } from "@hotwired/stimulus"

// Page-skeleton chooser: filters the radio list by search text and category,
// and points the live preview iframe at the checked skeleton. Each radio
// carries its own name, description and preview URLs in data attributes, so
// all wording comes from the server.
export default class extends Controller {
  static targets = [
    "option", "item", "search", "category", "list", "noResults",
    "stage", "device", "viewport", "frame", "loading", "empty", "name", "description", "link"
  ]
  static values = { frameTitle: { type: String, default: "Preview of {name}" } }

  connect() {
    this.category = ""
    this.select()
    this.revealSelected()
  }

  select() {
    const option = this.optionTargets.find((el) => el.checked)
    const data = option ? option.dataset : {}
    const url = data.previewUrl || ""

    this.viewportTarget.hidden = !url
    this.emptyTarget.hidden = Boolean(url)
    this.linkTarget.hidden = !url
    this.nameTarget.textContent = data.name || ""
    this.descriptionTarget.textContent = data.description || ""
    if (!url) return

    this.linkTarget.href = data.fullUrl
    this.frameTarget.title = this.frameTitleValue.replace("{name}", data.name)
    if (this.frameTarget.getAttribute("src") !== url) {
      this.loadingTarget.hidden = false
      this.frameTarget.setAttribute("src", url)
    }
  }

  filter() {
    const query = this.searchTarget.value.trim().toLowerCase()
    let matches = 0

    this.itemTargets.forEach((item) => {
      const pinned = item.dataset.pinned === "true"
      const show = pinned || (this.inCategory(item) && (item.dataset.searchText || "").includes(query))
      item.hidden = !show
      if (show && !pinned) matches += 1
    })

    this.noResultsTarget.hidden = matches > 0
  }

  pickCategory(event) {
    this.category = event.currentTarget.dataset.category
    this.press(this.categoryTargets, event.currentTarget)
    this.filter()
  }

  pickDevice(event) {
    this.stageTarget.dataset.device = event.currentTarget.dataset.device
    this.press(this.deviceTargets, event.currentTarget)
  }

  loaded() {
    this.loadingTarget.hidden = true
  }

  inCategory(item) {
    return !this.category || item.dataset.category === this.category
  }

  press(buttons, active) {
    buttons.forEach((button) => button.setAttribute("aria-pressed", String(button === active)))
  }

  // Scroll only the list (never the page) so the checked row is in view.
  revealSelected() {
    const option = this.optionTargets.find((el) => el.checked)
    if (!option) return

    const item = this.itemTargets.find((el) => el.contains(option))
    const list = this.listTarget
    list.scrollTop = Math.max(0, item.offsetTop - (list.clientHeight - item.offsetHeight) / 2)
  }
}
