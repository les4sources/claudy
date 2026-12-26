// L'invitation à installer Claudy (Michael 2026-10-29), cachée par défaut : le
// contrôleur Stimulus `pwa-install` ne la montre que là où l'installation est
// possible, jamais dans l'app installée, plus du tout après « Plus tard ».
import { memo } from 'react'

import { Button } from '../ui'

export const InstallInvite = memo(function InstallInvite() {
  return (
    <div className="ui-install" data-controller="pwa-install" hidden>
      <img className="ui-install-i" src="/icons/claudy-96.png" alt="" width={44} height={44} />
      <div className="ui-install-t">
        <b>Claudy sur ton téléphone</b>
        <p data-pwa-install-target="install">Une icône sur l’écran d’accueil, qui s’ouvre en une seconde et se relit sans réseau.</p>
        <p data-pwa-install-target="ios" hidden>
          Dans Safari, touche Partager puis « Sur l’écran d’accueil ».
        </p>
      </div>
      <div className="ui-install-a">
        <Button small variant="primary" data-pwa-install-target="install" data-action="pwa-install#install">
          Installer
        </Button>
        <Button small data-action="pwa-install#dismiss">
          Plus tard
        </Button>
      </div>
    </div>
  )
})
