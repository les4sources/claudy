// Point d'entrée des formulaires publics des mises au vert (Michael, 2026-12-22)
// et des stages et formations (2026-12-26).
//
// À part d'`inertia.tsx` : ces pages sont publiques, à la charte du funnel, sans
// la coquille de la nouvelle interface, ni Turbo, ni Stimulus. Elles ne chargent
// que leurs propres écrans.
import { createInertiaApp } from '@inertiajs/react'
import type { ComponentType } from 'react'

import 'intl-tel-input/build/css/intlTelInput.css'
import '~/stylesheets/public.css'
import '~/stylesheets/retreat.css'

type PageModule = { default: ComponentType<any> }

const pages = import.meta.glob<PageModule>(['../pages/public/{retreats,workshops}/*.tsx', '!../pages/**/*.test.tsx'], { eager: true })

createInertiaApp({
  resolve: (name: string) => pages[`../pages/${name}.tsx`],
  strictMode: true,
  progress: { color: '#0B3D3A', delay: 250 },
})
