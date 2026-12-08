import { describe, it, expect, beforeEach } from "vitest"
import Controller from "controllers/page_skeleton_picker_controller"
import { mountController, controllerFor } from "../support/stimulus.js"

// The frame target is a <div> stand-in: happy-dom would try to fetch a real
// iframe's src, and the controller only reads and writes attributes on it.

const row = ({ key, name, category, search, checked = false, pinned = false, preview = true }) => {
  const data = [`data-name="${name}"`, `data-description="${name} description"`]
  if (preview && key) data.push(`data-preview-url="/preview/${key}?embed=1"`, `data-full-url="/preview/${key}"`)
  const itemAttrs = pinned ? 'data-pinned="true"' : `data-category="${category}" data-search-text="${search}"`
  return `
    <label data-page-skeleton-picker-target="item" ${itemAttrs}>
      <input type="radio" name="skeleton" value="${key || ""}" id="opt-${key || "none"}" ${checked ? "checked" : ""}
             data-page-skeleton-picker-target="option" data-action="change->page-skeleton-picker#select" ${data.join(" ")}>
    </label>`
}

const html = ({ rows, frameSrc = "", titleValue = true, categories = true }) => `
<div data-controller="page-skeleton-picker" ${titleValue ? 'data-page-skeleton-picker-frame-title-value="Vista de {name}"' : ""}>
  <input type="search" data-page-skeleton-picker-target="search" data-action="input->page-skeleton-picker#filter">
  ${categories ? `
  <button type="button" data-category="" aria-pressed="true" data-page-skeleton-picker-target="category" data-action="page-skeleton-picker#pickCategory">All</button>
  <button type="button" data-category="mobile" aria-pressed="false" data-page-skeleton-picker-target="category" data-action="page-skeleton-picker#pickCategory">Mobile</button>` : ""}
  <div data-page-skeleton-picker-target="list">
    ${rows.join("")}
    <p data-page-skeleton-picker-target="noResults" hidden>none</p>
  </div>
  <div data-page-skeleton-picker-target="stage" data-device="desktop">
    <button type="button" data-device="desktop" aria-pressed="true" data-page-skeleton-picker-target="device" data-action="page-skeleton-picker#pickDevice">D</button>
    <button type="button" data-device="mobile" aria-pressed="false" data-page-skeleton-picker-target="device" data-action="page-skeleton-picker#pickDevice">M</button>
    <div data-page-skeleton-picker-target="viewport">
      <div ${frameSrc ? `src="${frameSrc}"` : ""} title="initial" data-page-skeleton-picker-target="frame" data-action="load->page-skeleton-picker#loaded"></div>
      <div data-page-skeleton-picker-target="loading" hidden></div>
    </div>
    <div data-page-skeleton-picker-target="empty"></div>
  </div>
  <p data-page-skeleton-picker-target="name"></p>
  <p data-page-skeleton-picker-target="description"></p>
  <a data-page-skeleton-picker-target="link" href="#">Open</a>
</div>`

const standardRows = (checkedKey) => [
  row({ name: "None", pinned: true, checked: !checkedKey }),
  row({ key: "glass", name: "Glass", category: "general", search: "glass glassmorphism", checked: checkedKey === "glass" }),
  row({ key: "cinema", name: "Cinema", category: "mobile", search: "cinema dark", checked: checkedKey === "cinema" })
]

const target = (el, name) => el.querySelector(`[data-page-skeleton-picker-target="${name}"]`)
const visibleItems = (el) =>
  [...el.querySelectorAll('[data-page-skeleton-picker-target="item"]')].filter((item) => !item.hidden).map((item) => item.textContent.trim() || item.querySelector("input").dataset.name)

describe("page-skeleton-picker controller", () => {
  describe("with a stored skeleton", () => {
    let application, element, controller

    beforeEach(async () => {
      ;({ application, element } = await mountController("page-skeleton-picker", Controller,
        html({ rows: standardRows("glass"), frameSrc: "/preview/glass?embed=1" })))
      controller = controllerFor(application, element, "page-skeleton-picker")
    })

    it("shows the checked skeleton without reloading an already-framed preview", () => {
      expect(target(element, "viewport").hidden).toBe(false)
      expect(target(element, "empty").hidden).toBe(true)
      expect(target(element, "link").hidden).toBe(false)
      expect(target(element, "link").getAttribute("href")).toBe("/preview/glass")
      expect(target(element, "name").textContent).toBe("Glass")
      expect(target(element, "description").textContent).toBe("Glass description")
      expect(target(element, "frame").title).toBe("Vista de Glass")
      expect(target(element, "loading").hidden).toBe(true)
      expect(target(element, "list").scrollTop).toBe(0)
    })

    it("points the frame at a newly checked skeleton and shows loading until it loads", () => {
      const cinema = element.querySelector("#opt-cinema")
      cinema.checked = true
      cinema.dispatchEvent(new Event("change", { bubbles: true }))

      expect(target(element, "frame").getAttribute("src")).toBe("/preview/cinema?embed=1")
      expect(target(element, "frame").title).toBe("Vista de Cinema")
      expect(target(element, "link").getAttribute("href")).toBe("/preview/cinema")
      expect(target(element, "loading").hidden).toBe(false)

      target(element, "frame").dispatchEvent(new Event("load"))
      expect(target(element, "loading").hidden).toBe(true)
    })

    it("switches to the empty preview when none is checked, keeping the framed page", () => {
      const none = element.querySelector("#opt-none")
      none.checked = true
      controller.select()

      expect(target(element, "viewport").hidden).toBe(true)
      expect(target(element, "empty").hidden).toBe(false)
      expect(target(element, "link").hidden).toBe(true)
      expect(target(element, "name").textContent).toBe("None")
      expect(target(element, "frame").getAttribute("src")).toBe("/preview/glass?embed=1")
    })

    it("filters by search text, keeping the pinned none row and flagging no results", () => {
      const search = target(element, "search")
      search.value = "  DARK "
      controller.filter()
      expect(visibleItems(element)).toEqual(["None", "Cinema"])
      expect(target(element, "noResults").hidden).toBe(true)

      search.value = "zzz"
      controller.filter()
      expect(visibleItems(element)).toEqual(["None"])
      expect(target(element, "noResults").hidden).toBe(false)
    })

    it("filters by category and resets with the all chip", () => {
      const [all, mobile] = element.querySelectorAll('[data-page-skeleton-picker-target="category"]')
      mobile.click()
      expect(visibleItems(element)).toEqual(["None", "Cinema"])
      expect(mobile.getAttribute("aria-pressed")).toBe("true")
      expect(all.getAttribute("aria-pressed")).toBe("false")

      all.click()
      expect(visibleItems(element)).toEqual(["None", "Glass", "Cinema"])
      expect(all.getAttribute("aria-pressed")).toBe("true")
    })

    it("switches the preview device", () => {
      const [desktop, mobile] = element.querySelectorAll('[data-page-skeleton-picker-target="device"]')
      mobile.click()
      expect(target(element, "stage").dataset.device).toBe("mobile")
      expect(mobile.getAttribute("aria-pressed")).toBe("true")
      expect(desktop.getAttribute("aria-pressed")).toBe("false")

      desktop.click()
      expect(target(element, "stage").dataset.device).toBe("desktop")
    })
  })

  it("starts on the empty preview when none is checked", async () => {
    const { element } = await mountController("page-skeleton-picker", Controller, html({ rows: standardRows(null) }))

    expect(target(element, "viewport").hidden).toBe(true)
    expect(target(element, "empty").hidden).toBe(false)
    expect(target(element, "frame").hasAttribute("src")).toBe(false)
    expect(target(element, "name").textContent).toBe("None")
  })

  it("uses the default frame title and tolerates rows without search text", async () => {
    const rows = [
      row({ key: "plain", name: "Plain", category: "general", search: "", checked: true }),
      `<label data-page-skeleton-picker-target="item" data-category="general"><input type="radio" name="skeleton"></label>`
    ]
    const { application, element } = await mountController("page-skeleton-picker", Controller,
      html({ rows, titleValue: false, categories: false }))
    const controller = controllerFor(application, element, "page-skeleton-picker")

    expect(target(element, "frame").title).toBe("Preview of Plain")
    target(element, "search").value = "x"
    controller.filter()
    expect(target(element, "noResults").hidden).toBe(false)
  })

  it("clears the preview wording when no radio is checked", async () => {
    const rows = [row({ key: "glass", name: "Glass", category: "general", search: "glass" })]
    const { element } = await mountController("page-skeleton-picker", Controller, html({ rows }))

    expect(target(element, "viewport").hidden).toBe(true)
    expect(target(element, "name").textContent).toBe("")
    expect(target(element, "description").textContent).toBe("")
  })
})
