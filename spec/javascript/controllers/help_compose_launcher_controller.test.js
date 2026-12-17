import { describe, it, expect, afterEach, vi } from "vitest"
import Controller from "controllers/help_compose_launcher_controller"
import { OPEN_EVENT } from "controllers/help_compose_controller"
import { mountController, click } from "../support/stimulus.js"

describe("help-compose-launcher controller", () => {
  let listener

  const listen = () => {
    listener = vi.fn()
    window.addEventListener(OPEN_EVENT, listener)
  }

  afterEach(() => {
    window.removeEventListener(OPEN_EVENT, listener)
  })

  it("asks the dialog to open and return focus to the launcher itself", async () => {
    const { element } = await mountController("help-compose-launcher", Controller,
      `<button data-controller="help-compose-launcher" data-action="help-compose-launcher#open">Contact support</button>`)
    listen()
    const outer = vi.fn()
    document.body.addEventListener("click", outer)
    click(element)
    expect(listener).toHaveBeenCalledTimes(1)
    expect(listener.mock.calls[0][0].detail.returnFocus).toBe(element)
    expect(outer).not.toHaveBeenCalled()
    document.body.removeEventListener("click", outer)
  })

  it("returns focus to the configured element when it exists", async () => {
    const { element } = await mountController("help-compose-launcher", Controller, `
      <button id="help-menu-trigger">?</button>
      <button data-controller="help-compose-launcher" data-help-compose-launcher-return-focus-value="#help-menu-trigger"
              data-action="help-compose-launcher#open">Contact support</button>`)
    listen()
    click(element)
    expect(listener.mock.calls[0][0].detail.returnFocus).toBe(document.getElementById("help-menu-trigger"))
  })

  it("falls back to itself when the configured element is missing", async () => {
    const { element } = await mountController("help-compose-launcher", Controller, `
      <button data-controller="help-compose-launcher" data-help-compose-launcher-return-focus-value="#missing"
              data-action="help-compose-launcher#open">Contact support</button>`)
    listen()
    click(element)
    expect(listener.mock.calls[0][0].detail.returnFocus).toBe(element)
  })
})
