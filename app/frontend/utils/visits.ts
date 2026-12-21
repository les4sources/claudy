// Options de visite Inertia partagées par les écrans React.

// Un geste sur la page (cocher, renommer, déplacer) : on reste où l'on est,
// sans perdre ce qui est ouvert ni la position de défilement. Le contrôleur
// Rails répond par `redirect_to` vers la page, qui se recharge en JSON.
export const keep = { preserveScroll: true, preserveState: true } as const

// Même chose, mais l'état local repart des nouvelles props (un formulaire qui
// doit se vider après l'envoi, une liste qui change de forme).
export const keepScroll = { preserveScroll: true } as const
