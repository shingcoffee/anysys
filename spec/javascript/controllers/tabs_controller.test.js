import { describe, it, expect, beforeEach, afterEach, vi } from "vitest"
import Controller from "controllers/tabs_controller"
import { mountController, controllerFor } from "../support/stimulus.js"

const tab = (id) =>
  `<button data-tabs-target="tab" data-tabs-id="${id}" data-action="click->tabs#select">${id}</button>`
const roleTab = (id) =>
  `<button type="button" role="tab" data-tabs-target="tab" data-tabs-id="${id}" data-action="click->tabs#select keydown->tabs#navigate">${id}</button>`
const panel = (id, inner = "") =>
  `<div data-tabs-target="panel" data-tabs-id="${id}">${inner || `${id} content`}</div>`

const html = (active = "", extras = "") =>
  `<div data-controller="tabs" ${active ? `data-tabs-active-value="${active}"` : ""}` +
    ` data-tabs-active-class="border-accent text-accent"` +
    ` data-tabs-inactive-class="border-transparent text-text-muted">` +
    tab("one") + tab("two") +
    panel("one") + panel("two") +
    extras +
  `</div>`

const roleHtml = (opts = {}) =>
  `<div data-controller="tabs" data-tabs-active-value="${opts.active || "one"}"` +
    ` data-tabs-active-class="border-accent text-accent"` +
    ` data-tabs-inactive-class="border-transparent text-text-muted"` +
    `${opts.urlParam ? ` data-tabs-url-param-value="${opts.urlParam}"` : ""}>` +
    roleTab("one") + roleTab("two") + roleTab("three") +
    panel("one", `<input id="in-one">`) +
    panel("two", `<input id="in-two" required>`) +
    (opts.blankPanel ? `<div data-tabs-target="panel"><input id="in-blank"></div>` : "") +
    panel("three") +
    (opts.field ? `<input type="hidden" name="tab" value="${opts.active || "one"}" data-tabs-target="field">` : "") +
  `</div>`

const activePanels = (el) =>
  [...el.querySelectorAll("[data-tabs-target='panel']")].filter((p) => !p.classList.contains("hidden")).map((p) => p.dataset.tabsId)

describe("tabs controller", () => {
  beforeEach(() => {
    window.history.replaceState(null, "", "/")
  })

  afterEach(() => {
    window.history.replaceState(null, "", "/")
  })

  it("activates the first tab by default when no active value is set", async () => {
    const { element } = await mountController("tabs", Controller, html())
    expect(activePanels(element)).toEqual(["one"])
    const firstTab = element.querySelector("[data-tabs-id='one']")
    expect(firstTab.classList.contains("border-accent")).toBe(true)
    expect(firstTab.classList.contains("text-accent")).toBe(true)
  })

  it("honors the active value on connect", async () => {
    const { element } = await mountController("tabs", Controller, html("two"))
    expect(activePanels(element)).toEqual(["two"])
  })

  it("select() switches the visible panel and updates active value", async () => {
    const { application, element } = await mountController("tabs", Controller, html())
    const ctrl = controllerFor(application, element, "tabs")
    ctrl.select({ preventDefault() {}, currentTarget: element.querySelector("[data-tabs-id='two']") })
    expect(activePanels(element)).toEqual(["two"])
    expect(ctrl.activeValue).toBe("two")
    const inactive = element.querySelector("[data-tabs-id='one']")
    expect(inactive.classList.contains("border-transparent")).toBe(true)
    expect(inactive.classList.contains("text-text-muted")).toBe(true)
  })

  it("sets aria-selected on the active tab", async () => {
    const { element } = await mountController("tabs", Controller, html())
    const first = element.querySelector("[data-tabs-id='one']")
    const second = element.querySelector("[data-tabs-id='two']")
    expect(first.getAttribute("aria-selected")).toBe("true")
    expect(second.getAttribute("aria-selected")).toBe("false")
  })

  it("select() no-ops when the tab has no id", async () => {
    const { application, element } = await mountController("tabs", Controller, html())
    const ctrl = controllerFor(application, element, "tabs")
    const replace = vi.spyOn(window.history, "replaceState")
    ctrl.select({ preventDefault() {}, currentTarget: document.createElement("button") })
    expect(activePanels(element)).toEqual(["one"])
    expect(replace).not.toHaveBeenCalled()
    replace.mockRestore()
  })

  it("sets every field target to the shown id", async () => {
    const extras = `<input data-tabs-target="field" value=""><input data-tabs-target="field" value="">`
    const { application, element } = await mountController("tabs", Controller, html("one", extras))
    const ctrl = controllerFor(application, element, "tabs")
    expect([...element.querySelectorAll("[data-tabs-target='field']")].map((f) => f.value)).toEqual(["one", "one"])
    ctrl.select({ preventDefault() {}, currentTarget: element.querySelector("[data-tabs-id='two']") })
    expect([...element.querySelectorAll("[data-tabs-target='field']")].map((f) => f.value)).toEqual(["two", "two"])
  })

  it("does not write the URL on connect even when urlParam is set", async () => {
    window.history.replaceState({ keep: true }, "", "/settings?foo=1")
    const replace = vi.spyOn(window.history, "replaceState")
    await mountController("tabs", Controller, roleHtml({ urlParam: "tab", active: "two" }))
    expect(replace).not.toHaveBeenCalled()
    expect(window.location.search).toBe("?foo=1")
    replace.mockRestore()
  })

  it("select() writes the urlParam and preserves history.state", async () => {
    window.history.replaceState({ turbo: { restoration: 1 } }, "", "/settings?foo=1")
    const { application, element } = await mountController("tabs", Controller, roleHtml({ urlParam: "tab" }))
    const ctrl = controllerFor(application, element, "tabs")
    ctrl.select({ preventDefault() {}, currentTarget: element.querySelector("[data-tabs-id='two']") })
    const url = new URL(window.location.href)
    expect(url.searchParams.get("tab")).toBe("two")
    expect(url.searchParams.get("foo")).toBe("1")
    expect(window.history.state).toEqual({ turbo: { restoration: 1 } })
  })

  it("select() without urlParam leaves the location unchanged", async () => {
    window.history.replaceState(null, "", "/settings")
    const { application, element } = await mountController("tabs", Controller, html())
    const ctrl = controllerFor(application, element, "tabs")
    const replace = vi.spyOn(window.history, "replaceState")
    ctrl.select({ preventDefault() {}, currentTarget: element.querySelector("[data-tabs-id='two']") })
    expect(replace).not.toHaveBeenCalled()
    expect(window.location.pathname).toBe("/settings")
    replace.mockRestore()
  })

  it("reveal() shows the panel that contains the event target", async () => {
    const { application, element } = await mountController("tabs", Controller, roleHtml())
    const ctrl = controllerFor(application, element, "tabs")
    ctrl.reveal({ target: element.querySelector("#in-two") })
    expect(activePanels(element)).toEqual(["two"])
  })

  it("reveal() no-ops when the target is outside every panel or the panel has no id", async () => {
    const { application, element } = await mountController("tabs", Controller, roleHtml({ blankPanel: true }))
    const ctrl = controllerFor(application, element, "tabs")
    ctrl.reveal({ target: document.createElement("input") })
    expect(activePanels(element)).toEqual(["one"])
    ctrl.reveal({ target: element.querySelector("#in-blank") })
    expect(activePanels(element)).toEqual(["one"])
  })

  it("sets roving tabindex only on tabs with role=tab", async () => {
    const { application, element } = await mountController("tabs", Controller, roleHtml())
    const ctrl = controllerFor(application, element, "tabs")
    const one = element.querySelector("[data-tabs-id='one']")
    const two = element.querySelector("[data-tabs-id='two']")
    expect(one.tabIndex).toBe(0)
    expect(two.tabIndex).toBe(-1)
    ctrl.select({ preventDefault() {}, currentTarget: two })
    expect(one.tabIndex).toBe(-1)
    expect(two.tabIndex).toBe(0)

    const { element: plain } = await mountController("tabs", Controller, html())
    expect(plain.querySelector("[data-tabs-id='one']").hasAttribute("tabindex")).toBe(false)
  })

  it("navigate() moves with arrows wrapping, Home, and End, and ignores other keys", async () => {
    const { application, element } = await mountController("tabs", Controller, roleHtml({ urlParam: "tab" }))
    const ctrl = controllerFor(application, element, "tabs")
    const one = element.querySelector("[data-tabs-id='one']")
    const two = element.querySelector("[data-tabs-id='two']")
    const three = element.querySelector("[data-tabs-id='three']")
    const focus = { one: vi.spyOn(one, "focus"), two: vi.spyOn(two, "focus"), three: vi.spyOn(three, "focus") }

    const press = (el, key) => {
      const event = { key, preventDefault: vi.fn(), currentTarget: el }
      ctrl.navigate(event)
      return event
    }

    let event = press(one, "ArrowRight")
    expect(event.preventDefault).toHaveBeenCalled()
    expect(activePanels(element)).toEqual(["two"])
    expect(focus.two).toHaveBeenCalled()

    event = press(two, "ArrowRight")
    expect(activePanels(element)).toEqual(["three"])

    event = press(three, "ArrowRight")
    expect(activePanels(element)).toEqual(["one"])

    event = press(one, "ArrowLeft")
    expect(activePanels(element)).toEqual(["three"])

    event = press(three, "Home")
    expect(activePanels(element)).toEqual(["one"])
    expect(focus.one).toHaveBeenCalled()

    event = press(one, "End")
    expect(activePanels(element)).toEqual(["three"])
    expect(new URL(window.location.href).searchParams.get("tab")).toBe("three")

    event = press(three, "Tab")
    expect(event.preventDefault).not.toHaveBeenCalled()
    expect(activePanels(element)).toEqual(["three"])
  })

  it("navigate() no-ops when there are no tab targets", async () => {
    const { application, element } = await mountController(
      "tabs",
      Controller,
      `<div data-controller="tabs"></div>`
    )
    const ctrl = controllerFor(application, element, "tabs")
    const event = { key: "ArrowRight", preventDefault: vi.fn(), currentTarget: element }
    ctrl.navigate(event)
    expect(event.preventDefault).not.toHaveBeenCalled()
  })
})
