import { Application } from "@hotwired/stimulus"
// @ts-expect-error contrôleur Stimulus en JavaScript, sans types
import UiSideController from "./ui_side_controller"

// L'infobulle du nom recouvrait « Me déconnecter » quand le menu du compte
// était ouvert (Michael, 2026-12-27).
describe("ui-side", () => {
  let app: Application

  beforeEach(async () => {
    document.body.innerHTML = `
      <nav data-controller="ui-side"
           data-action="mouseover->ui-side#showTip mouseout->ui-side#hideTip click->ui-side#hideTip">
        <details><summary data-tip="Michael">M</summary><button>Me déconnecter</button></details>
        <div data-ui-side-target="tip" hidden></div>
      </nav>`
    app = Application.start()
    app.register("ui-side", UiSideController)
    await new Promise((resolve) => setTimeout(resolve))
  })

  afterEach(() => app.stop())

  const tip = () => document.querySelector<HTMLElement>("[data-ui-side-target=tip]")!
  const summary = () => document.querySelector("summary")!
  const hover = () => summary().dispatchEvent(new MouseEvent("mouseover", { bubbles: true }))

  it("montre le nom au survol, menu fermé", () => {
    hover()
    expect(tip().hidden).toBe(false)
    expect(tip().textContent).toBe("Michael")
  })

  it("retire l'infobulle au clic et ne la remontre pas tant que le menu est ouvert", () => {
    hover()
    summary().dispatchEvent(new MouseEvent("click", { bubbles: true }))
    expect(tip().hidden).toBe(true)

    document.querySelector("details")!.open = true
    hover()
    expect(tip().hidden).toBe(true)
  })
})
