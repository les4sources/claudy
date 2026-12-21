import type { ComponentType } from 'react'

// Les props que Rails passe à la page du catalogue (DesignSystemController).
export type DsQuery = { q: string; statut: string; types: string[]; page: number; tri: string; sens: 'asc' | 'desc'; mois: string; jour: string }

export type DsProps = {
  slug: string | null
  query: DsQuery
  urls: { essai: string; geste: string; directUpload: string; blobTemplate: string }
}

export type DsGroup = 'Fondations' | 'Mise en page' | 'Formulaires' | 'Données' | 'Actions' | 'Retours' | 'Navigation'

// Une page du catalogue : un bloc, quand s'en servir, ce qu'il remplace dans
// les vues Slim, et ses démos (variantes et états).
export type DsEntry = {
  slug: string
  group: DsGroup
  title: string
  summary: string
  replaces?: string
  components: string[]
  Demo: ComponentType<{ props: DsProps }>
}
