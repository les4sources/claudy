import { ICONS, type IconName } from './glyphs'

// Équivalent React de `ui_icon` (InterfaceHelper) : trait Lucide en currentColor.
export function Icon({ name, size = 20, className }: { name: IconName; size?: number; className?: string }) {
  return (
    <svg
      className={['ui-ico', className].filter(Boolean).join(' ')}
      width={size}
      height={size}
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth={1.75}
      strokeLinecap="round"
      strokeLinejoin="round"
      aria-hidden="true"
      // Tracés constants de glyphs.ts, jamais une donnée venue du serveur.
      dangerouslySetInnerHTML={{ __html: ICONS[name] }}
    />
  )
}
