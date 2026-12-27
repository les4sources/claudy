import type { ReactNode } from 'react'

import { Badge, Row, Rows } from '../ui'
import { PlantThumb } from './PlantThumb'
import type { PlantRef } from './types'

export type PlantRowItem = PlantRef & { title?: string; detail?: ReactNode }

// Des plantes en lignes : chacune ouvre son point sur la carte, ou sa fiche si
// elle n'est pas encore placée.
export function PlantRows({ plants }: { plants: PlantRowItem[] }) {
  return (
    <Rows>
      {plants.map((plant) => (
        <Row
          key={plant.id}
          whole
          href={plant.url}
          lead={<PlantThumb plant={plant} />}
          title={plant.title ?? plant.name}
          sub={[
            [plant.number && `N° ${plant.number}`, plant.detail].filter(Boolean).map((part, index) => (
              <span key={index}>
                {index > 0 && ' · '}
                {part}
              </span>
            )),
            !plant.placed && !plant.dead && <Badge tone="yellow">À placer</Badge>,
          ]}
        />
      ))}
    </Rows>
  )
}
