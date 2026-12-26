// Un séjour, en pleine page (`/stays/:id`) : la même fiche que le panneau, et
// son fil de commentaires.
import { Head } from '@inertiajs/react'

import { CommentThread, type ThreadProps } from '../../components/comments/CommentThread'
import { StaySheet } from '../../components/stays/StaySheet'
import type { Sheet } from '../../components/stays/types'

export default function Show({ sheet, thread }: { sheet: Sheet; thread: ThreadProps }) {
  return (
    <>
      <Head title={sheet.title} />
      <div className="ui-sd-page">
        <div className="ui-card">
          <StaySheet initial={sheet} />
        </div>
        <CommentThread thread={thread} />
      </div>
    </>
  )
}
