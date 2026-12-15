// Pictogrammes et formes de statut du design system v2, pour React.
//
// COPIES À L'IDENTIQUE de `InterfaceHelper::ICONS` et `STATUS_SHAPES` (Ruby),
// la source de vérité : `spec/frontend/design_system_parity_spec.rb` échoue si
// une valeur diffère. Pour un nouveau pictogramme, copier sa ligne depuis
// app/helpers/interface_helper.rb (même nom, même tracé).

export const ICONS = {
  calendar: '<rect x="3" y="4" width="18" height="18" rx="2"/><path d="M16 2v4M8 2v4M3 10h18"/>',
  bed: '<path d="M2 4v16M2 8h18a2 2 0 0 1 2 2v10M2 17h20M6 8v9"/>',
  in: '<path d="M15 3h4a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2h-4M10 17l5-5-5-5M15 12H3"/>',
  out: '<path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4M16 17l5-5-5-5M21 12H9"/>',
  search: '<circle cx="11" cy="11" r="7"/><path d="m20 20-3.5-3.5"/>',
  right: '<path d="m9 18 6-6-6-6"/>',
  sun: '<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.93 4.93l1.41 1.41M17.66 17.66l1.41 1.41M2 12h2M20 12h2M6.34 17.66l-1.41 1.41M19.07 4.93l-1.41 1.41"/>',
  x: '<path d="M18 6 6 18M6 6l12 12"/>',
} as const
export type IconName = keyof typeof ICONS

export const STATUS_SHAPES = {
  wait: '<circle cx="6" cy="6" r="4.5" fill="none" stroke="currentColor" stroke-width="1.6" stroke-dasharray="2.2 1.6"/>',
  pre: '<circle cx="6" cy="6" r="4.5" fill="none" stroke="currentColor" stroke-width="1.6"/><path d="M6 1.5a4.5 4.5 0 0 1 0 9z" fill="currentColor"/>',
  ok: '<circle cx="6" cy="6" r="5.5" fill="currentColor"/><path d="M3.6 6.2l1.6 1.6 3.2-3.4" fill="none" stroke="#fff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>',
  off: '<circle cx="6" cy="6" r="4.5" fill="none" stroke="currentColor" stroke-width="1.6"/><path d="M3 9 9 3" stroke="currentColor" stroke-width="1.6"/>',
  todo: '<path d="M6 1 11 10H1z" fill="currentColor"/><path d="M6 4.5v2.5" stroke="#fcf4cc" stroke-width="1.4" stroke-linecap="round"/><circle cx="6" cy="8.6" r=".8" fill="#fcf4cc"/>',
  no: '<rect x="1" y="1" width="10" height="10" rx="2.5" fill="currentColor"/><path d="M4 4l4 4M8 4 4 8" stroke="#fbe6e2" stroke-width="1.5" stroke-linecap="round"/>',
} as const
export type StatusKind = keyof typeof STATUS_SHAPES
