import { Controller } from "@hotwired/stimulus"

// Tab/panel switcher. The active/inactive tab styling is supplied by the host
// element via the Stimulus Classes API (data-tabs-active-class /
// data-tabs-inactive-class), so the class strings live only in the view.
// Optional: a `field` target mirrors the active id (e.g. a hidden input);
// `urlParam` writes that id to the query string on user select only.
export default class extends Controller {
  static targets = ["tab", "panel", "field"]
  static classes = ["active", "inactive"]
  static values = {
    active: { type: String, default: "" },
    urlParam: { type: String, default: "" }
  }

  connect() {
    if (this.activeValue) {
      this.show(this.activeValue)
    } else if (this.tabTargets.length > 0) {
      this.show(this.tabTargets[0].dataset.tabsId)
    }
  }

  select(event) {
    event.preventDefault()
    const id = event.currentTarget.dataset.tabsId
    if (!id) return
    this.show(id)
    if (!this.urlParamValue) return
    const url = new URL(window.location.href)
    url.searchParams.set(this.urlParamValue, id)
    history.replaceState(history.state, "", url)
  }

  reveal(event) {
    const panel = this.panelTargets.find(p => p.contains(event.target))
    if (!panel) return
    const id = panel.dataset.tabsId
    if (id) this.show(id)
  }

  navigate(event) {
    const tabs = this.tabTargets
    const count = tabs.length
    if (count === 0) return

    const current = tabs.indexOf(event.currentTarget)
    let index
    switch (event.key) {
      case "ArrowRight":
        index = (current + 1 + count) % count
        break
      case "ArrowLeft":
        index = (current - 1 + count) % count
        break
      case "Home":
        index = 0
        break
      case "End":
        index = count - 1
        break
      default:
        return
    }

    event.preventDefault()
    const tab = tabs[index]
    this.select({ preventDefault() {}, currentTarget: tab })
    tab.focus()
  }

  show(id) {
    this.tabTargets.forEach(tab => {
      const active = tab.dataset.tabsId === id
      this.activeClasses.forEach(cls => tab.classList.toggle(cls, active))
      this.inactiveClasses.forEach(cls => tab.classList.toggle(cls, !active))
      tab.setAttribute("aria-selected", active ? "true" : "false")
      if (tab.getAttribute("role") === "tab") {
        tab.tabIndex = active ? 0 : -1
      }
    })

    this.panelTargets.forEach(panel => {
      panel.classList.toggle("hidden", panel.dataset.tabsId !== id)
    })

    this.fieldTargets.forEach(field => {
      field.value = id
    })

    this.activeValue = id
  }
}
