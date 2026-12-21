import { router } from '@inertiajs/react'
import { useState } from 'react'

import { Button, Confirm, Dialog, FormActions, FullScreen, IconButton, Menu, Notice, SearchableSelect, Term, TextField, Toast, Tooltip } from '../../ui'
import { keep } from '../../../utils/visits'
import { ACCOUNTS } from '../fixtures'
import { Rules, Specimen, Variant, Variants } from '../Specimen'
import type { DsProps } from '../types'

export function MessagesDemo({ props }: { props: DsProps }) {
  const [toast, setToast] = useState<string | null>(null)
  const send = (kind: string, label: string) => router.post(props.urls.geste, { back: 'messages', kind, label }, keep)
  return (
    <>
      <Specimen
        title="Message en tête de page (Flash)"
        note="La réponse de Rails après un geste ou un formulaire. Il reste en haut de l’écran, même si le geste était tout en bas : quelques secondes pour un « c’est fait », jusqu’à la croix pour un refus. Clique pour en recevoir un vrai."
        code={'redirect_to …, notice: "…" · alert: "…" · info: "…"'}
      >
        <Variants>
          <Variant label="notice · réussi">
            <Button small onClick={() => send('notice', 'Facture validée')}>
              Recevoir un « c’est fait »
            </Button>
          </Variant>
          <Variant label="info · à savoir">
            <Button small onClick={() => send('info', 'Email envoyé au client')}>
              Recevoir une info
            </Button>
          </Variant>
          <Variant label="alert · refusé">
            <Button small onClick={() => send('alert', 'Mois arrêté')}>
              Recevoir un refus
            </Button>
          </Variant>
        </Variants>
      </Specimen>
      <Specimen title="Message en bas d’écran (Toast)" note="Court, il part seul après 6 secondes ; avec « Annuler » après un geste réversible." code={'<Toast message="…" onUndo={…} onClose={…} />'}>
        <Variants>
          <Variant label="avec Annuler">
            <Button small onClick={() => setToast('Action archivée.')}>
              Montrer
            </Button>
          </Variant>
        </Variants>
        <Toast message={toast} onClose={() => setToast(null)} onUndo={() => undefined} />
      </Specimen>
      <Rules dos={['Le message dit ce qui s’est passé, au passé : « Facture validée. »', 'Un refus dit pourquoi et quoi faire.']} donts={['Un message pour un geste dont le résultat se voit déjà à l’écran.']} />
    </>
  )
}

export function NoticesDemo() {
  return (
    <>
      <Specimen title="Encarts" note="Dans la page, ils restent : une aide, un point d’attention, un succès durable, un blocage. Forme + mot, comme les statuts." code={'<Notice tone="todo" title="…">…</Notice>'}>
        <div className="ui-form">
          <Notice tone="info" title="Comment ça marche">
            Chaque ligne de banque entre « à affecter » ; affecte-la à un compte ou rapproche-la de ce qu’elle paie.
          </Notice>
          <Notice tone="todo" title="3 factures attendent ta validation" action={<Button small>Voir</Button>}>
            La plus ancienne date du 2 décembre.
          </Notice>
          <Notice tone="info" title="Le relevé est prêt" action={<Button small variant="primary">Envoyer</Button>}>
            Une action principale garde sa couleur dans un encart.
          </Notice>
          <Notice tone="ok">Le mois de novembre est arrêté et transmis à la comptable.</Notice>
          <Notice tone="no" title="Le mois est arrêté">
            Plus rien ne s’y écrit. Pour corriger, rouvre-le depuis l’arrêté du mois.
          </Notice>
        </div>
      </Specimen>
    </>
  )
}

export function DialogsDemo() {
  const [modal, setModal] = useState(false)
  const [drawer, setDrawer] = useState(false)
  const [confirm, setConfirm] = useState(false)
  const [full, setFull] = useState(false)
  const [editing, setEditing] = useState(false)
  const [account, setAccount] = useState('612000')
  const [toast, setToast] = useState<string | null>(null)
  return (
    <>
      <Specimen title="Fenêtres" note="Panneau à droite pour une fiche ou un formulaire (la page reste visible derrière) ; fenêtre centrée pour une question courte. Échap, la croix ou un clic dehors ferme ; si tu as tapé ou choisi quelque chose, la fenêtre demande d’abord." code={'<Dialog kind="drawer" open={…} onClose={…} title="…" dirty={form.isDirty} footer={…}>…</Dialog>'}>
        <Variants>
          <Variant label="panneau (drawer)">
            <Button small onClick={() => setDrawer(true)}>
              Ouvrir le panneau
            </Button>
          </Variant>
          <Variant label="fenêtre (modal)">
            <Button small onClick={() => setModal(true)}>
              Ouvrir la fenêtre
            </Button>
          </Variant>
          <Variant label="panneau avec formulaire">
            <Button small onClick={() => setEditing(true)}>
              Modifier la ligne
            </Button>
          </Variant>
          <Variant label="plein écran (FullScreen)">
            <Button small onClick={() => setFull(true)}>
              Ouvrir en grand
            </Button>
          </Variant>
          <Variant label="confirmation (Confirm)">
            <Button small variant="danger" onClick={() => setConfirm(true)}>
              Supprimer…
            </Button>
          </Variant>
        </Variants>
      </Specimen>
      <Dialog
        kind="drawer"
        open={drawer}
        onClose={() => setDrawer(false)}
        over="Séjour #1428"
        title="Famille Dupont"
        footer={
          <>
            <Button variant="primary" onClick={() => setDrawer(false)}>
              Confirmer
            </Button>
            <Button variant="ghost" onClick={() => setDrawer(false)}>
              Fermer
            </Button>
          </>
        }
      >
        <p>La fiche du séjour s’ouvre ici, par-dessus la liste, qui reste à sa place.</p>
      </Dialog>
      <Dialog kind="drawer" open={editing} onClose={() => setEditing(false)} over="Banque" title="Modifier la ligne">
        <form
          className="ui-form"
          onSubmit={(event) => {
            event.preventDefault()
            setEditing(false)
            setToast('Ligne enregistrée.')
          }}
        >
          <p>La liste, le menu et le message passent au-dessus du panneau et répondent au clic.</p>
          <TextField label="Libellé" defaultValue="Électricité de novembre" />
          <SearchableSelect label="Compte" options={ACCOUNTS} value={account} onChange={setAccount} />
          <FormActions>
            <Button type="submit" variant="primary">
              Enregistrer
            </Button>
            <Button variant="ghost" onClick={() => setEditing(false)}>
              Annuler
            </Button>
            <Menu label="Plus d’actions" items={[{ label: 'Dupliquer', icon: 'copy', onSelect: () => setToast('Ligne dupliquée.') }]} />
          </FormActions>
        </form>
      </Dialog>
      <Toast message={toast} onClose={() => setToast(null)} onUndo={() => undefined} />
      {full && (
        <FullScreen label="Vue plein écran" onEscape={() => setFull(false)}>
          <div className="ds-full">
            <p className="ui-phrase">Une vue qui prend tout l’écran, comme le mode réunion.</p>
            <Button onClick={() => setFull(false)}>Quitter</Button>
          </div>
        </FullScreen>
      )}
      <Dialog
        open={modal}
        onClose={() => setModal(false)}
        title="Renvoyer la confirmation ?"
        footer={
          <>
            <Button variant="primary" onClick={() => setModal(false)}>
              Renvoyer
            </Button>
            <Button variant="ghost" onClick={() => setModal(false)}>
              Annuler
            </Button>
          </>
        }
      >
        <p>Le client reçoit à nouveau l’email de confirmation, avec la composition à jour.</p>
      </Dialog>
      <Confirm open={confirm} title="Supprimer cette ligne ?" confirmLabel="Supprimer" danger onConfirm={() => setConfirm(false)} onCancel={() => setConfirm(false)}>
        Elle part à la corbeille ; on peut l’en sortir pendant 30 jours.
      </Confirm>
      <Rules dos={['Le bouton de confirmation répète le verbe : « Supprimer », pas « Oui ».', 'Pour confirmer une annulation, l’autre bouton dit ce qu’on garde : « Garder le séjour ».', 'Sur téléphone, la fenêtre monte du bas et le panneau prend tout l’écran.']} donts={['Une fenêtre qui en ouvre une autre.', '« Annuler le séjour » à côté de « Annuler ».']} />
    </>
  )
}

export function TooltipsDemo() {
  return (
    <>
      <Specimen title="Infobulle" note="Une précision courte, au survol ET au clavier. Jamais une information indispensable." code={'<Tooltip text="…"><IconButton … /></Tooltip>'}>
        <Variants>
          <Variant label="sur un bouton-icône">
            <Tooltip text="Copier le lien de paiement">
              <IconButton icon="copy" label="Copier" title="" />
            </Tooltip>
          </Variant>
          <Variant label="terme expliqué (Term)">
            <p className="ds-body">
              Passé au <Term definition="489100 : Bons cadeaux à honorer. La vente d’un bon n’est pas une recette, son usage l’est.">compte 489100</Term>.
            </p>
          </Variant>
        </Variants>
      </Specimen>
    </>
  )
}
