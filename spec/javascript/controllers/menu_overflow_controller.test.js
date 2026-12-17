import { describe, it, expect, afterEach, vi } from "vitest"
import Controller from "controllers/menu_overflow_controller"
import { mountController, controllerFor } from "../support/stimulus.js"

const html = `
  <div data-controller="menu-overflow">
    <ul>
      <li data-menu-overflow-target="item" data-width="100"><a href="/home">Home</a></li>
      <li data-menu-overflow-target="item" data-width="120"><a href="/users" aria-current="page">Users</a></li>
      <li data-menu-overflow-target="item" data-width="150"><details id="payments-menu"><summary>Payments</summary></details></li>
      <li>
        <details data-menu-overflow-target="more" data-width="80" hidden>
          <summary>More</summary>
          <div data-menu-overflow-target="overflowItem" hidden><a href="/home">Home</a></div>
          <div data-menu-overflow-target="overflowItem" hidden><a href="/users" aria-current="page">Users</a></div>
          <div data-menu-overflow-target="overflowItem" hidden><a href="/payments">Payments</a></div>
        </details>
      </li>
    </ul>
  </div>`

let resizeCallback

class FakeResizeObserver {
  constructor(callback) {
    resizeCallback = callback
    this.observe = vi.fn()
    this.disconnect = vi.fn()
    FakeResizeObserver.instance = this
  }
}

// Hidden elements take no space, as in a real layout.
function stubWidths(root, available) {
  root.getBoundingClientRect = () => ({ width: available })
  root.querySelectorAll("[data-width]").forEach((element) => {
    element.getBoundingClientRect = () => ({ width: element.hidden ? 0 : Number(element.dataset.width) })
  })
}

describe("menu-overflow controller", () => {
  let application, root, items, entries, more, summary

  async function mount(available, fonts = undefined) {
    vi.stubGlobal("ResizeObserver", FakeResizeObserver)
    Object.defineProperty(document, "fonts", { value: fonts, configurable: true })
    const mounted = await mountController("menu-overflow", Controller, html)
    application = mounted.application
    root = mounted.element
    // happy-dom has no layout, so connect() measured zeros; lay out again with widths.
    stubWidths(root, available)
    controllerFor(application, root, "menu-overflow").layout()
    items = [...root.querySelectorAll("[data-menu-overflow-target='item']")]
    entries = [...root.querySelectorAll("[data-menu-overflow-target='overflowItem']")]
    more = root.querySelector("[data-menu-overflow-target='more']")
    summary = more.querySelector("summary")
  }

  afterEach(() => {
    application?.stop()
    vi.unstubAllGlobals()
    delete document.fonts
  })

  it("shows every destination and hides More when they all fit", async () => {
    await mount(400)

    expect(items.map((item) => item.hidden)).toEqual([false, false, false])
    expect(entries.map((entry) => entry.hidden)).toEqual([true, true, true])
    expect(more.hidden).toBe(true)
    expect(summary.getAttribute("aria-current")).toBeNull()
  })

  it("moves trailing destinations into More, leaving room for the More tab", async () => {
    // 100 + 120 + 150 = 370 > 330; with More (80): 80 + 100 + 120 = 300 fits, + 150 does not.
    await mount(330)

    expect(items.map((item) => item.hidden)).toEqual([false, false, true])
    expect(entries.map((entry) => entry.hidden)).toEqual([true, true, false])
    expect(more.hidden).toBe(false)
    expect(summary.getAttribute("aria-current")).toBeNull()
  })

  it("marks More active when the current destination has moved into it", async () => {
    // 80 + 100 = 180 fits, + 120 does not.
    await mount(200)

    expect(items.map((item) => item.hidden)).toEqual([false, true, true])
    expect(entries.map((entry) => entry.hidden)).toEqual([true, false, false])
    expect(summary.getAttribute("aria-current")).toBe("page")
  })

  it("moves everything into More when not even the first destination fits", async () => {
    await mount(120)

    expect(items.map((item) => item.hidden)).toEqual([true, true, true])
    expect(entries.map((entry) => entry.hidden)).toEqual([false, false, false])
    expect(more.hidden).toBe(false)
  })

  it("re-lays out on resize and closes More once everything fits again", async () => {
    await mount(200)
    more.open = true

    root.getBoundingClientRect = () => ({ width: 500 })
    resizeCallback()

    expect(items.map((item) => item.hidden)).toEqual([false, false, false])
    expect(more.hidden).toBe(true)
    expect(more.open).toBe(false)
    expect(summary.getAttribute("aria-current")).toBeNull()
  })

  it("closes an open dropdown whose tab moves into More", async () => {
    await mount(400)
    const payments = root.querySelector("#payments-menu")
    payments.open = true

    root.getBoundingClientRect = () => ({ width: 330 })
    resizeCallback()

    expect(items[2].hidden).toBe(true)
    expect(payments.open).toBe(false)
    expect(more.open).toBe(false)
  })

  it("observes its own size and re-lays out once web fonts load", async () => {
    let loaded
    const ready = new Promise((resolve) => { loaded = resolve })
    await mount(400, { ready })

    expect(FakeResizeObserver.instance.observe).toHaveBeenCalledWith(root)

    root.getBoundingClientRect = () => ({ width: 200 })
    loaded()
    await ready
    await Promise.resolve()

    expect(more.hidden).toBe(false)
  })

  it("stops observing on disconnect", async () => {
    await mount(400)

    controllerFor(application, root, "menu-overflow").disconnect()

    expect(FakeResizeObserver.instance.disconnect).toHaveBeenCalled()
  })
})
