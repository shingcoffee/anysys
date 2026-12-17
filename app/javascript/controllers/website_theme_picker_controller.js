import { Controller } from "@hotwired/stimulus"

// Live theme preview. Token class maps are supplied by the server via
// Stimulus values. Preset radios carry their token set in data-tokens;
// picking one checks the matching token radios, and drifting from it
// reveals "customized".
export default class extends Controller {
  static targets = [
    "token", "preview", "stage", "kicker", "headline", "body", "button", "preset", "customized"
  ]
  static values = { tokens: { type: Object, default: {} } }

  connect() {
    this.apply()
  }

  apply() {
    this.syncCustomized()
    const appearance = this.selectedValue("appearance")
    const accent = this.selectedValue("accent")
    const type = this.selectedValue("type")
    const density = this.selectedValue("density")
    const corners = this.selectedValue("corners")
    const neutral = this.selectedValue("neutral")
    const looks = this.tokensValue[appearance]
    if (!looks) return

    const accentPack = (looks.accents || {})[accent] || {}
    const typePack = (this.tokensValue.types || {})[type] || {}
    const densityPack = (this.tokensValue.densities || {})[density] || {}
    const cornerPack = (this.tokensValue.corners || {})[corners] || {}
    const neutralPack = (this.tokensValue.neutrals || {})[neutral] || {}

    this.stylePreview(looks, typePack, densityPack, [typePack.style, cornerPack.style, neutralPack.style])
    this.styleKicker(accentPack)
    this.styleHeadline(typePack)
    this.styleBody(looks, typePack)
    this.styleButton(accentPack, cornerPack)
    this.writePreviewData({ appearance, accent, type, density, corners, neutral })
  }

  applyPreset(event) {
    const tokens = this.presetTokens(event.currentTarget)
    this.tokenTargets.forEach((el) => {
      if (el.dataset.token in tokens) el.checked = el.value === tokens[el.dataset.token]
    })
    this.apply()
  }

  syncCustomized() {
    if (!this.hasCustomizedTarget) return
    const preset = this.hasPresetTarget ? this.presetTargets.find((el) => el.checked) : null
    const tokens = preset ? this.presetTokens(preset) : {}
    const drifted = Object.keys(tokens).some((token) => this.selectedValue(token) !== tokens[token])
    this.customizedTargets.forEach((badge) => {
      badge.classList.toggle("hidden", !(preset && drifted && badge.dataset.preset === preset.value))
    })
  }

  presetTokens(el) {
    try {
      const tokens = JSON.parse(el.dataset.tokens || "{}")
      return tokens && typeof tokens === "object" ? tokens : {}
    } catch {
      return {}
    }
  }

  selectedValue(token) {
    if (!this.hasTokenTarget) return ""
    const input = this.tokenTargets.find((el) => el.dataset.token === token && el.checked)
    return input ? input.value : ""
  }

  stylePreview(looks, typePack, densityPack, styles) {
    if (!this.hasPreviewTarget) return
    const extras = [looks.page, typePack.body]
    if (!this.hasStageTarget) extras.push(densityPack.pad)
    this.applyClass(this.previewTarget, extras.filter(Boolean).join(" "))
    this.previewTarget.style.cssText = styles.filter(Boolean).join(" ")
    if (this.hasStageTarget) this.applyClass(this.stageTarget, densityPack.pad)
  }

  styleKicker(accentPack) {
    if (!this.hasKickerTarget) return
    this.applyClass(this.kickerTarget, accentPack.kicker)
  }

  styleHeadline(typePack) {
    if (!this.hasHeadlineTarget) return
    this.applyClass(this.headlineTarget, typePack.headline)
  }

  styleBody(looks, typePack) {
    if (!this.hasBodyTarget) return
    this.applyClass(this.bodyTarget, [looks.muted, typePack.body].filter(Boolean).join(" "))
  }

  styleButton(accentPack, cornerPack) {
    if (!this.hasButtonTarget) return
    this.applyClass(this.buttonTarget, [cornerPack.button, accentPack.button].filter(Boolean).join(" "))
  }

  writePreviewData(tokens) {
    if (!this.hasPreviewTarget) return
    Object.entries(tokens).forEach(([token, value]) => { this.previewTarget.dataset[token] = value })
  }

  applyClass(el, extra) {
    const base = el.dataset.baseClass || ""
    el.className = [base, extra].filter(Boolean).join(" ")
  }
}
