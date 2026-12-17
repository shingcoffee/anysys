import { describe, it, expect, beforeEach, afterEach, vi } from "vitest"
import Controller from "controllers/menu_placement_controller"
import { mountController, controllerFor, tick } from "../support/stimulus.js"

const html = `
  <div id="clipper" style="overflow: hidden; height: 120px;">
    <details data-controller="menu-placement" data-action="toggle->menu-placement#reposition">
      <summary>More</summary>
      <div data-menu-placement-target="panel" class="absolute right-0 mt-1">
        <a href="#">Preview</a>
      </div>
    </details>
  </div>`

function stubRect(el, rect) {
  el.getBoundingClientRect = () => ({ top: 0, bottom: 0, height: 0, left: 0, right: 0, width: 0, ...rect })
}

describe("menu-placement controller", () => {
  let details, panel, summary, application

  beforeEach(async () => {
    vi.stubGlobal("innerWidth", 1200)
    vi.stubGlobal("innerHeight", 800)
    const mounted = await mountController("menu-placement", Controller, html)
    details = mounted.element
    application = mounted.application
    panel = details.querySelector("[data-menu-placement-target='panel']")
    summary = details.querySelector("summary")
  })

  afterEach(() => {
    vi.unstubAllGlobals()
    // Application#stop does not disconnect controllers, so an open menu would
    // leave its document listeners attached for the next test.
    controllerFor(application, details, "menu-placement")?.disconnect()
    application?.stop()
  })

  function toggle(open) {
    details.open = open
    details.dispatchEvent(new Event("toggle"))
    return tick()
  }

  it("pins the menu with position:fixed below the trigger when it fits", async () => {
    stubRect(summary, { top: 100, bottom: 132, right: 1100, left: 1068, width: 32, height: 32 })
    stubRect(panel, { top: 136, bottom: 216, height: 80, width: 176, left: 924, right: 1100 })

    await toggle(true)

    expect(panel.style.position).toBe("fixed")
    expect(panel.style.top).toBe("136px") // 132 + 4
    expect(panel.style.bottom).toBe("auto")
    expect(panel.style.right).toBe("100px") // 1200 - 1100
    expect(panel.style.zIndex).toBe("50")
  })

  it("flips above the trigger when there is more room above than below", async () => {
    stubRect(summary, { top: 720, bottom: 752, right: 1100, left: 1068, width: 32, height: 32 })
    // First measure (below) overflows viewport
    stubRect(panel, { top: 756, bottom: 936, height: 180, width: 176, left: 924, right: 1100 })

    await toggle(true)

    expect(panel.style.position).toBe("fixed")
    expect(panel.style.top).toBe("auto")
    expect(panel.style.bottom).toBe("84px") // 800 - 720 + 4
  })

  it("clears fixed styles when the menu closes", async () => {
    stubRect(summary, { top: 100, bottom: 132, right: 1100, left: 1068, width: 32, height: 32 })
    stubRect(panel, { top: 136, bottom: 216, height: 80, width: 176, left: 924, right: 1100 })

    await toggle(true)
    expect(panel.style.position).toBe("fixed")

    await toggle(false)
    expect(panel.style.position).toBe("")
    expect(panel.style.top).toBe("")
    expect(panel.style.bottom).toBe("")
    expect(panel.style.right).toBe("")
    expect(panel.style.zIndex).toBe("")
  })

  it("does nothing when closed on first toggle", async () => {
    await toggle(false)
    expect(panel.style.position).toBe("")
  })

  it("closes when clicking outside the details element", async () => {
    stubRect(summary, { top: 100, bottom: 132, right: 1100, left: 1068, width: 32, height: 32 })
    stubRect(panel, { top: 136, bottom: 216, height: 80, width: 176, left: 924, right: 1100 })
    await toggle(true)
    expect(details.open).toBe(true)

    document.body.dispatchEvent(new MouseEvent("click", { bubbles: true }))
    await tick()

    expect(details.open).toBe(false)
    expect(panel.style.position).toBe("")
  })

  it("does not close when clicking inside the details element", async () => {
    stubRect(summary, { top: 100, bottom: 132, right: 1100, left: 1068, width: 32, height: 32 })
    stubRect(panel, { top: 136, bottom: 216, height: 80, width: 176, left: 924, right: 1100 })
    await toggle(true)

    panel.dispatchEvent(new MouseEvent("click", { bubbles: true }))
    await tick()

    expect(details.open).toBe(true)
    expect(panel.style.position).toBe("fixed")
  })

  it("repositions on window resize while open", async () => {
    stubRect(summary, { top: 100, bottom: 132, right: 1100, left: 1068, width: 32, height: 32 })
    stubRect(panel, { top: 136, bottom: 216, height: 80, width: 176, left: 924, right: 1100 })
    await toggle(true)

    stubRect(summary, { top: 100, bottom: 132, right: 1000, left: 968, width: 32, height: 32 })
    window.dispatchEvent(new Event("resize"))
    await tick()

    expect(panel.style.right).toBe("200px") // 1200 - 1000
  })

  it("tears down listeners and clears styles on disconnect", async () => {
    stubRect(summary, { top: 100, bottom: 132, right: 1100, left: 1068, width: 32, height: 32 })
    stubRect(panel, { top: 136, bottom: 216, height: 80, width: 176, left: 924, right: 1100 })
    await toggle(true)
    expect(panel.style.position).toBe("fixed")

    const controller = controllerFor(application, details, "menu-placement")
    controller.disconnect()

    expect(panel.style.position).toBe("")
  })

  it("keeps below placement when it overflows but there is not enough room above", async () => {
    stubRect(summary, { top: 40, bottom: 72, right: 1100, left: 1068, width: 32, height: 32 })
    stubRect(panel, { top: 76, bottom: 356, height: 280, width: 176, left: 924, right: 1100 })

    await toggle(true)

    expect(panel.style.top).toBe("76px")
    expect(panel.style.bottom).toBe("auto")
  })

  it("no-ops reposition when the panel target is missing", async () => {
    panel.removeAttribute("data-menu-placement-target")
    await toggle(true)
    expect(panel.style.position).toBe("")
  })

  it("clears styles safely when the panel target is removed before disconnect", async () => {
    stubRect(summary, { top: 100, bottom: 132, right: 1100, left: 1068, width: 32, height: 32 })
    stubRect(panel, { top: 136, bottom: 216, height: 80, width: 176, left: 924, right: 1100 })
    await toggle(true)
    expect(panel.style.position).toBe("fixed")

    panel.removeAttribute("data-menu-placement-target")
    const controller = controllerFor(application, details, "menu-placement")
    expect(() => controller.disconnect()).not.toThrow()
  })

  it("ignores outside-click handler when the menu is already closed", async () => {
    stubRect(summary, { top: 100, bottom: 132, right: 1100, left: 1068, width: 32, height: 32 })
    stubRect(panel, { top: 136, bottom: 216, height: 80, width: 176, left: 924, right: 1100 })
    await toggle(true)
    await toggle(false)

    const controller = controllerFor(application, details, "menu-placement")
    expect(() => {
      controller.boundCloseOnOutside({ target: document.body })
    }).not.toThrow()
    expect(details.open).toBe(false)
  })

  it("disconnects cleanly when never opened", async () => {
    const controller = controllerFor(application, details, "menu-placement")
    expect(() => controller.disconnect()).not.toThrow()
  })

  it("lines the panel up with the trigger's left edge when aligned to start", async () => {
    details.setAttribute("data-menu-placement-align-value", "start")
    stubRect(summary, { top: 100, bottom: 148, right: 420, left: 300, width: 120, height: 48 })
    stubRect(panel, { top: 152, bottom: 252, height: 100, width: 288, left: 132, right: 420 })

    await toggle(true)

    expect(panel.style.left).toBe("300px")
    expect(panel.style.right).toBe("auto")
    expect(panel.style.top).toBe("152px")
  })

  it("falls back to the trigger's right edge when a start-aligned panel would leave the viewport", async () => {
    details.setAttribute("data-menu-placement-align-value", "start")
    stubRect(summary, { top: 100, bottom: 148, right: 1100, left: 1000, width: 100, height: 48 })
    stubRect(panel, { top: 152, bottom: 252, height: 100, width: 288, left: 812, right: 1100 })

    await toggle(true)

    expect(panel.style.left).toBe("auto")
    expect(panel.style.right).toBe("100px")
  })

  it("consumes Escape and returns focus to the trigger when focus was inside", async () => {
    stubRect(summary, { top: 100, bottom: 132, right: 1100, left: 1068, width: 32, height: 32 })
    stubRect(panel, { top: 136, bottom: 216, height: 80, width: 176, left: 924, right: 1100 })
    await toggle(true)
    const link = panel.querySelector("a")
    link.focus()
    const outer = vi.fn()
    document.addEventListener("keydown", outer)

    const event = new KeyboardEvent("keydown", { key: "Escape", bubbles: true, cancelable: true })
    link.dispatchEvent(event)
    document.removeEventListener("keydown", outer)

    expect(details.open).toBe(false)
    expect(event.defaultPrevented).toBe(true)
    expect(outer).not.toHaveBeenCalled()
    expect(panel.style.position).toBe("")
    expect(document.activeElement).toBe(summary)
  })

  it("closes on Escape without moving focus when nothing has focus", async () => {
    stubRect(summary, { top: 100, bottom: 132, right: 1100, left: 1068, width: 32, height: 32 })
    stubRect(panel, { top: 136, bottom: 216, height: 80, width: 176, left: 924, right: 1100 })
    await toggle(true)
    document.activeElement.blur()

    document.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true }))

    expect(details.open).toBe(false)
    expect(document.activeElement).toBe(document.body)
  })

  it("leaves Escape to another focused surface", async () => {
    document.body.insertAdjacentHTML("beforeend", `<input id="elsewhere">`)
    const elsewhere = document.getElementById("elsewhere")
    stubRect(summary, { top: 100, bottom: 132, right: 1100, left: 1068, width: 32, height: 32 })
    stubRect(panel, { top: 136, bottom: 216, height: 80, width: 176, left: 924, right: 1100 })
    await toggle(true)
    elsewhere.focus()

    const event = new KeyboardEvent("keydown", { key: "Escape", bubbles: true, cancelable: true })
    elsewhere.dispatchEvent(event)

    expect(details.open).toBe(true)
    expect(event.defaultPrevented).toBe(false)
    expect(document.activeElement).toBe(elsewhere)
  })

  it("ignores other keys while open", async () => {
    stubRect(summary, { top: 100, bottom: 132, right: 1100, left: 1068, width: 32, height: 32 })
    stubRect(panel, { top: 136, bottom: 216, height: 80, width: 176, left: 924, right: 1100 })
    await toggle(true)

    document.dispatchEvent(new KeyboardEvent("keydown", { key: "ArrowDown", bubbles: true }))

    expect(details.open).toBe(true)
  })

  it("stops listening for Escape once closed", async () => {
    stubRect(summary, { top: 100, bottom: 132, right: 1100, left: 1068, width: 32, height: 32 })
    stubRect(panel, { top: 136, bottom: 216, height: 80, width: 176, left: 924, right: 1100 })
    await toggle(true)
    await toggle(false)

    const event = new KeyboardEvent("keydown", { key: "Escape", bubbles: true, cancelable: true })
    document.dispatchEvent(event)

    expect(event.defaultPrevented).toBe(false)
  })

  it("anchors to the details element when summary is absent", async () => {
    summary.remove()
    stubRect(details, { top: 100, bottom: 132, right: 1100, left: 1068, width: 32, height: 32 })
    stubRect(panel, { top: 136, bottom: 216, height: 80, width: 176, left: 924, right: 1100 })

    await toggle(true)

    expect(panel.style.position).toBe("fixed")
    expect(panel.style.top).toBe("136px")
  })
})
