import { describe, it, expect, beforeEach, vi } from "vitest"
import Controller from "controllers/help_menu_controller"
import { mountController, click, tick } from "../support/stimulus.js"

const html = `
  <div data-controller="help-menu">
    <button data-help-menu-target="trigger" data-action="click->help-menu#toggle" data-role="toggle" aria-expanded="false">?</button>
    <div data-help-menu-target="panel" class="hidden" data-role="panel">
      <a href="/docs" data-action="click->help-menu#close" data-role="docs">Docs</a>
    </div>
  </div>`

describe("help-menu controller", () => {
  let element
  const panelHidden = () => element.querySelector("[data-role='panel']").classList.contains("hidden")
  const trigger = () => element.querySelector("[data-role='toggle']")

  beforeEach(async () => {
    ;({ element } = await mountController("help-menu", Controller, html))
  })

  it("toggles the panel and aria-expanded", () => {
    expect(panelHidden()).toBe(true)
    click(trigger())
    expect(panelHidden()).toBe(false)
    expect(trigger().getAttribute("aria-expanded")).toBe("true")
    click(trigger())
    expect(panelHidden()).toBe(true)
    expect(trigger().getAttribute("aria-expanded")).toBe("false")
  })

  it("announces itself to peer top-bar menus only when opening", () => {
    const seen = vi.fn()
    document.addEventListener("anysys:topbar-menu-open", seen)
    click(trigger())
    click(trigger())
    expect(seen).toHaveBeenCalledTimes(1)
    document.removeEventListener("anysys:topbar-menu-open", seen)
  })

  it("closes when a menu item is chosen", () => {
    click(trigger())
    click(element.querySelector("[data-role='docs']"))
    expect(panelHidden()).toBe(true)
    expect(trigger().getAttribute("aria-expanded")).toBe("false")
  })

  it("closes on an outside click but not on an inside one", () => {
    click(trigger())
    element.querySelector("[data-role='panel']").dispatchEvent(new Event("click", { bubbles: true }))
    expect(panelHidden()).toBe(false)
    document.body.dispatchEvent(new Event("click", { bubbles: true }))
    expect(panelHidden()).toBe(true)
  })

  it("closes on Escape and ignores other keys", () => {
    click(trigger())
    document.dispatchEvent(new KeyboardEvent("keydown", { key: "Enter" }))
    expect(panelHidden()).toBe(false)
    document.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape" }))
    expect(panelHidden()).toBe(true)
  })

  it("closes when a peer top-bar menu opens", () => {
    click(trigger())
    document.dispatchEvent(new CustomEvent("anysys:topbar-menu-open", {
      detail: { source: document.createElement("div") }
    }))
    expect(panelHidden()).toBe(true)
  })

  it("removes its document listeners on disconnect", async () => {
    const removeSpy = vi.spyOn(document, "removeEventListener")
    element.remove()
    await tick()
    expect(removeSpy).toHaveBeenCalledWith("click", expect.any(Function))
    expect(removeSpy).toHaveBeenCalledWith("keydown", expect.any(Function))
    expect(removeSpy).toHaveBeenCalledWith("anysys:topbar-menu-open", expect.any(Function))
    removeSpy.mockRestore()
  })
})
