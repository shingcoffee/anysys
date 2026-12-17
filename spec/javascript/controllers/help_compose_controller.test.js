import { describe, it, expect, beforeEach, afterEach, vi } from "vitest"
import Controller, { OPEN_EVENT } from "controllers/help_compose_controller"
import { mountController, click, tick } from "../support/stimulus.js"

const html = `
  <button data-role="opener">Contact support</button>
  <div class="hidden" data-role="dialog"
       data-controller="help-compose"
       data-action="help-compose:open@window->help-compose#open keydown@document->help-compose#closeOnEscape">
    <div data-action="click->help-compose#close" data-role="backdrop"></div>
    <form>
      <input type="hidden" name="authenticity_token" value="t" />
      <input data-role="subject" value="draft" />
      <ul data-help-attachments-target="list"><li>chip</li></ul>
      <p data-help-attachments-target="error">too big</p>
      <button type="submit" data-help-attachments-target="submit" disabled data-role="submit">Send</button>
    </form>
    <button type="button" data-action="click->help-compose#close" data-role="cancel">Cancel</button>
  </div>`

const open = (detail) => window.dispatchEvent(new CustomEvent(OPEN_EVENT, detail === undefined ? {} : { detail }))

describe("help-compose controller", () => {
  let element
  const q = (role) => document.querySelector(`[data-role='${role}']`)
  const locked = () => document.documentElement.classList.contains("overflow-hidden")

  beforeEach(async () => {
    document.documentElement.classList.remove("overflow-hidden")
    ;({ element } = await mountController("help-compose", Controller, html))
  })

  afterEach(() => {
    document.documentElement.classList.remove("overflow-hidden")
  })

  it("opens on the window event, locks scroll, and focuses the first visible field", () => {
    const focus = vi.spyOn(q("subject"), "focus")
    open({ returnFocus: q("opener") })
    expect(element.classList.contains("hidden")).toBe(false)
    expect(locked()).toBe(true)
    expect(focus).toHaveBeenCalled()
  })

  it("closes from the cancel button, resets the draft, and returns focus to the opener", () => {
    open({ returnFocus: q("opener") })
    q("subject").value = "changed"
    click(q("cancel"))
    expect(element.classList.contains("hidden")).toBe(true)
    expect(locked()).toBe(false)
    expect(q("subject").value).toBe("draft")
    expect(element.querySelector("[data-help-attachments-target='list']").children).toHaveLength(0)
    const error = element.querySelector("[data-help-attachments-target='error']")
    expect(error.textContent).toBe("")
    expect(error.classList.contains("hidden")).toBe(true)
    expect(q("submit").disabled).toBe(false)
    expect(document.activeElement).toBe(q("opener"))
  })

  it("closes from the backdrop without a focus target when opened without detail", () => {
    open()
    click(q("backdrop"))
    expect(element.classList.contains("hidden")).toBe(true)
    expect(locked()).toBe(false)
  })

  it("closes on Escape only", () => {
    open({ returnFocus: null })
    document.dispatchEvent(new KeyboardEvent("keydown", { key: "a" }))
    expect(element.classList.contains("hidden")).toBe(false)
    document.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape" }))
    expect(element.classList.contains("hidden")).toBe(true)
  })

  it("ignores close while already closed", () => {
    const focus = vi.spyOn(q("opener"), "focus")
    q("subject").value = "kept"
    click(q("cancel"))
    expect(q("subject").value).toBe("kept")
    expect(focus).not.toHaveBeenCalled()
  })

  it("unlocks scroll on disconnect", async () => {
    open()
    expect(locked()).toBe(true)
    element.remove()
    await tick()
    expect(locked()).toBe(false)
  })

  it("opens a dialog without a focusable field", async () => {
    ;({ element } = await mountController("help-compose", Controller,
      `<div class="hidden" data-controller="help-compose" data-action="help-compose:open@window->help-compose#open"></div>`))
    expect(() => open()).not.toThrow()
    expect(element.classList.contains("hidden")).toBe(false)
  })
})
