// Le fil de commentaires d'une fiche, branché sur `CommentsController` : la page
// lui passe tel quel ce que rend `Comments::ThreadProps` (Rails). Remplace
// `Comments::ThreadComponent` au fil des portages.
import type { ReactNode } from 'react'

import { sendVisit } from '../../utils/visits'
import { Thread, type Comment, type EditorUrls } from '../ui'

export type ThreadProps = {
  // L’ancre du fil : une liste y mène depuis son compteur de commentaires.
  domId: string
  comments: (Comment & { url: string })[]
  createUrl: string
  commentableType: string
  commentableId: number
  editor: EditorUrls
}

type Look = {
  title?: string | null
  placeholder?: string
  sendLabel?: string
  messageActions?: (comment: Comment) => ReactNode
  sendActions?: ReactNode
  children?: ReactNode
}

export function CommentThread({ thread, ...look }: { thread: ThreadProps } & Look) {
  const urlOf = (comment: Comment) => thread.comments.find(({ id }) => id === comment.id)!.url
  return (
    <div id={thread.domId}>
      <Thread
        {...look}
        comments={thread.comments}
        editor={thread.editor}
        onSend={(body) =>
          sendVisit('post', thread.createUrl, {
            comment: { commentable_type: thread.commentableType, commentable_id: thread.commentableId, body },
          })
        }
        onEdit={(comment, body) => sendVisit('patch', urlOf(comment), { comment: { body } })}
        onDelete={(comment) => sendVisit('delete', urlOf(comment))}
      />
    </div>
  )
}
