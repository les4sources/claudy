import type { Shell } from './types'

export const shell: Shell = {
  homeUrl: '/aujourdhui',
  title: 'Séjours',
  fullScreen: false,
  groups: [
    { label: null, entries: [
      { key: 'today', label: 'Aujourd’hui', icon: 'sun', url: '/aujourdhui', count: null, current: false },
      { key: 'home', label: 'Accueil', icon: 'home', url: '/', count: 3, current: true },
    ] },
    { label: 'Sourciers', entries: [{ key: 'cycles', label: 'Cycles', icon: 'cycle', url: '/organisation', count: null, current: false }] },
  ],
  footer: [{ key: 'settings', label: 'Paramètres', icon: 'sliders', url: '/experiences', count: null, current: false }],
  tabKeys: ['today', 'home'],
  subnavs: [
    { id: 'home', label: 'Accueil', entries: [
      { label: 'Agenda', path: '/', current: false },
      { label: 'Séjours', path: '/stays', current: true, count: 2 },
      { id: 'banque', label: 'Banque', current: false, entries: [{ label: 'Relevés', path: '/releves', current: false, hint: 'Les fichiers CODA.' }] },
    ] },
  ],
  account: {
    person: { name: 'Camille Renard', initials: 'CR', tone: 'y', photoUrl: null },
    roles: 'Sourcier',
    dashboardUrl: '/dashboard',
    links: [{ label: 'Mon tableau de bord', icon: 'grid', url: '/dashboard' }],
    signOutUrl: '/users/sign_out',
  },
  searchUrl: '/recherche',
  messenger: false,
}
