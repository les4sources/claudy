import { Tabs } from '../ui'

// Les deux écrans de Paramètres › Cuisine.
export function KitchenTabs({ current, settings, products }: { current: 'settings' | 'products'; settings: string; products: string }) {
  return (
    <Tabs
      label="Paramètres de la cuisine"
      items={[
        { label: 'Réglages', href: settings, current: current === 'settings' },
        { label: 'Produits du buffet', href: products, current: current === 'products' },
      ]}
    />
  )
}
