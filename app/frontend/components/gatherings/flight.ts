// L'envol d'une action ajoutée en mode réunion (Michael 2026-12-17) : une
// étiquette portant son libellé part du formulaire et file vers le tiroir
// « Actions du rassemblement », qui la reçoit d'un petit sursaut. Sans
// animation possible (mouvement réduit, navigateur sans Web Animations), le
// tiroir sursaute seul.

import { overlayHost } from '../ui/overlay'

const DURATION = 650

export function flyToDrawer(label: string, from: DOMRect | null | undefined): void {
  const target = document.querySelector<HTMLElement>('.gm-drawer-bar')
  if (!target) return
  const reduced = window.matchMedia?.('(prefers-reduced-motion: reduce)').matches ?? false
  if (!from || reduced || typeof document.body.animate !== 'function') {
    bump(target)
    return
  }

  const ghost = document.createElement('div')
  ghost.className = 'gm-flight'
  ghost.setAttribute('aria-hidden', 'true')
  ghost.textContent = label
  ghost.style.left = `${from.left}px`
  ghost.style.top = `${from.top}px`
  ghost.style.maxWidth = `${Math.max(from.width, 160)}px`
  // Dans la fenêtre plein écran, sinon il volerait derrière elle.
  overlayHost(target).appendChild(ghost)

  // Arrivée : le début de la barre du tiroir, là où est écrit son titre.
  const to = target.getBoundingClientRect()
  const dx = to.left + 40 - from.left
  const dy = to.top + to.height / 2 - (from.top + ghost.offsetHeight / 2)

  const flight = ghost.animate(
    [
      { transform: 'translate(0, 0) scale(1)', opacity: 1 },
      { transform: `translate(${dx * 0.35}px, ${dy * 0.15 - 40}px) scale(0.95)`, opacity: 1, offset: 0.3 },
      { transform: `translate(${dx}px, ${dy}px) scale(0.4)`, opacity: 0.2 },
    ],
    { duration: DURATION, easing: 'cubic-bezier(.5, 0, .6, 1)', fill: 'forwards' },
  )
  const land = () => {
    ghost.remove()
    bump(target)
  }
  flight.onfinish = land
  flight.oncancel = land
}

function bump(target: HTMLElement) {
  target.classList.remove('is-bump')
  // Relance l'animation CSS même si elle vient de jouer.
  void target.offsetWidth
  target.classList.add('is-bump')
  window.setTimeout(() => target.classList.remove('is-bump'), 900)
}
