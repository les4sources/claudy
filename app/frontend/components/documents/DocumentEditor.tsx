// Modifier un document Markdown sur place. L'enregistrer donne au fichier un
// nouveau contenu ; l'ancien reste dans ses versions précédentes. `base` dit à
// Rails de quel contenu on est parti : si quelqu'un l'a changé entre-temps, il
// refuse et la saisie reste ici.
import { useForm } from '@inertiajs/react'
import { lazy, Suspense, useState, type FormEvent } from 'react'

import { Button, Dialog, FormActions, FormErrors, UnsavedGuard } from '../ui'
import { addImage } from './images'
import type { MarkdownDocument } from './types'

// Tiptap pèse lourd : il n'arrive qu'à la première modification.
const MarkdownEditor = lazy(() => import('../guide/MarkdownEditor').then((module) => ({ default: module.MarkdownEditor })))

export function DocumentEditor({ document, onDone }: { document: MarkdownDocument; onDone: () => void }) {
  // Le document tel qu'il était à l'ouverture : un refus recharge les props.
  const [start] = useState(document)
  const [leaving, setLeaving] = useState(false)
  const form = useForm({ text: start.body, base: start.base })

  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.patch(start.submitUrl, { preserveScroll: true, onSuccess: onDone })
  }

  return (
    <form className="ui-form ui-docs-write ui-wr-form" onSubmit={submit} noValidate>
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <FormErrors errors={form.errors} labels={{ text: 'Le document' }} />
      <Suspense fallback={<div className="ui-wr ui-wr-wait" aria-busy="true" aria-label="L’éditeur arrive…" />}>
        <MarkdownEditor label="Contenu" initial={start.body} autoFocus={start.body === ''} levels={[1, 2, 3, 4, 5, 6]} uploadImage={(image) => addImage(image, start.imagesUrl)} onChange={(text) => form.setData('text', text)} />
      </Suspense>
      <FormActions>
        <Button type="submit" variant="primary" loading={form.processing}>
          Enregistrer
        </Button>
        <Button variant="ghost" onClick={() => (form.isDirty ? setLeaving(true) : onDone())}>
          Annuler
        </Button>
      </FormActions>
      <Dialog
        open={leaving}
        onClose={() => setLeaving(false)}
        title="Abandonner tes modifications ?"
        dirty={false}
        footer={
          <>
            <Button small variant="danger" onClick={onDone}>
              Abandonner
            </Button>
            <Button small onClick={() => setLeaving(false)}>
              Continuer à écrire
            </Button>
          </>
        }
      >
        <p>Ce que tu as écrit depuis le dernier enregistrement sera perdu.</p>
      </Dialog>
    </form>
  )
}
