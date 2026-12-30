import { router } from '@inertiajs/react'
import { useState } from 'react'

import { ActionButton, Button, Check, CheckboxField, CopyButton, Icon, IconButton, Menu, Row, Rows, SelectionBar, Toast } from '../../ui'
import { keep } from '../../../utils/visits'
import { Rules, Specimen, Variant, Variants } from '../Specimen'
import type { DsProps } from '../types'

export function ButtonsDemo() {
  return (
    <>
      <Specimen title="Variantes" note="Une seule action principale (teal) par écran. Les autres en contour ; « discret » pour Annuler ; « danger » pour supprimer." code={'<Button variant="primary" icon="check">Confirmer</Button>'}>
        <Variants>
          <Variant label="primary">
            <Button variant="primary" icon="check">
              Confirmer
            </Button>
          </Variant>
          <Variant label="secondary (défaut)">
            <Button icon="pencil">Modifier</Button>
          </Variant>
          <Variant label="ghost">
            <Button variant="ghost">Annuler</Button>
          </Variant>
          <Variant label="danger">
            <Button variant="danger" icon="trash">
              Supprimer
            </Button>
          </Variant>
        </Variants>
      </Specimen>
      <Specimen title="Tailles et états" note="« small » dans les lignes et les cartes (36 px) ; la taille normale fait 44 px, la cible du doigt. « loading » pendant un envoi (la largeur ne bouge pas, le focus reste) ; « disabled » quand ce n’est pas possible.">
        <Variants>
          <Variant label="small">
            <Button small icon="plus">
              Ajouter
            </Button>
          </Variant>
          <Variant label="small primary">
            <Button small variant="primary">
              Valider
            </Button>
          </Variant>
          <Variant label="désactivé">
            <Button variant="primary" disabled>
              Valider
            </Button>
          </Variant>
          <Variant label="en cours (loading)">
            <Button variant="primary" icon="check" loading>
              Valider
            </Button>
          </Variant>
          <Variant label="en cours, sans pictogramme">
            <Button loading>Enregistrer</Button>
          </Variant>
          <Variant label="lien (href)">
            <Button href="#" icon="external" external>
              Ouvrir le Guide
            </Button>
          </Variant>
        </Variants>
      </Specimen>
      <Specimen title="Bouton-icône" note="Rond, sans mot : son nom est lu par les lecteurs d’écran et montré en infobulle." code={'<IconButton icon="pencil" label="Modifier" />'}>
        <Variants>
          <Variant label="simple">
            <IconButton icon="pencil" label="Modifier" />
          </Variant>
          <Variant label="encadré (outlined)">
            <IconButton icon="x" label="Fermer" outlined />
          </Variant>
          <Variant label="petit (small)">
            <IconButton icon="trash" label="Supprimer" small />
          </Variant>
          <Variant label="menu ⋯">
            <Menu label="Plus d’actions" items={[{ label: 'Dupliquer', onSelect: () => undefined }, { label: 'Supprimer', danger: true, onSelect: () => undefined }]} />
          </Variant>
        </Variants>
      </Specimen>
      <Rules dos={['Le bouton dit ce qu’il fait : « Confirmer le séjour », pas « OK ».', 'L’action principale en premier (à gauche).']} donts={['Deux boutons teal côte à côte.', 'Un lien bleu souligné pour une action.']} />
    </>
  )
}

export function GesturesDemo({ props }: { props: DsProps }) {
  const [toast, setToast] = useState<string | null>(null)
  const back = { back: 'gestes' }
  return (
    <>
      <Specimen
        title="Geste qui envoie tout de suite"
        note="Le bouton poste vers le contrôleur Rails de toujours, qui répond par un message. On reste où l’on est. Essaie-les : rien n’est enregistré."
        code={'<ActionButton href={url} data={{ … }} icon="check">Valider</ActionButton>'}
      >
        <Variants>
          <Variant label="simple">
            <ActionButton href={props.urls.geste} data={{ ...back, label: 'Facture validée' }} icon="check" small>
              Valider
            </ActionButton>
          </Variant>
          <Variant label="avec confirmation">
            <ActionButton
              href={props.urls.geste}
              data={{ ...back, label: 'Séjour annulé', kind: 'info' }}
              small
              confirm={{ title: 'Annuler ce séjour ?', text: 'Le client reçoit un email d’annulation.', confirmLabel: 'Annuler le séjour', cancelLabel: 'Garder le séjour' }}
            >
              Annuler le séjour
            </ActionButton>
          </Variant>
          <Variant label="danger + confirmation">
            <ActionButton
              href={props.urls.geste}
              data={{ ...back, label: 'Ligne supprimée' }}
              variant="danger"
              icon="trash"
              small
              confirm={{ title: 'Supprimer cette ligne ?', text: 'Elle part à la corbeille.', confirmLabel: 'Supprimer', danger: true }}
            >
              Supprimer
            </ActionButton>
          </Variant>
          <Variant label="refusé par Rails">
            <ActionButton href={props.urls.geste} data={{ ...back, label: 'Mois arrêté', kind: 'alert' }} small>
              Comptabiliser
            </ActionButton>
          </Variant>
          <Variant label="pictogramme seul (iconOnly)">
            <ActionButton
              href={props.urls.geste}
              data={{ ...back, label: 'Ligne retirée' }}
              icon="trash"
              iconOnly
              small
              confirm={{ title: 'Retirer cette ligne ?', confirmLabel: 'Retirer', danger: true }}
            >
              Retirer la ligne
            </ActionButton>
          </Variant>
        </Variants>
      </Specimen>
      <Specimen title="Geste réversible : « Annuler » plutôt que « Tu es sûr·e ? »" note="Pour ce qui se défait (archiver, cocher, déplacer), pas de fenêtre de confirmation : le geste se fait, et un message en bas propose de l’annuler." code={'<Toast message={…} onUndo={…} onClose={…} />'}>
        <Button
          icon="folder"
          small
          onClick={() =>
            router.post(props.urls.geste, { ...back, label: 'Action archivée', kind: 'info' }, { ...keep, onSuccess: () => setToast('Action archivée.') })
          }
        >
          Archiver l’action
        </Button>
        <Toast message={toast} onClose={() => setToast(null)} onUndo={() => router.post(props.urls.geste, { ...back, label: 'Archivage annulé' }, keep)} />
      </Specimen>
      <Rules
        dos={['Confirmer seulement ce qui ne se défait pas ou écrit à quelqu’un (email au client).', 'Le bouton montre l’envoi et ne part pas deux fois.']}
        donts={['Le confirm() natif du navigateur (turbo_confirm) : il est laid et invisible sur téléphone.']}
      />
    </>
  )
}

export function MenuDemo() {
  const [last, setLast] = useState('rien encore')
  return (
    <Specimen title="Menu ⋯" note="Les actions rares d’une ligne ou d’une carte. Au clavier : flèches, Début, Fin, première lettre ; Échap rend le focus au bouton. En bas d’écran il s’ouvre vers le haut. Les titres groupent ; la suppression en rouge, en dernier. `button` l’ouvre d’un vrai bouton." code={'<Menu label="Actions" items={[{ heading }, { label, icon, onSelect }, { label, href }, { label, disabled, … }]} />'}>
      <Rows>
        <Row
          icon="bed"
          title="Famille Dupont"
          sub={[`Dernier choix : ${last}`]}
          aside={
            <Menu
              label="Actions du séjour"
              items={[
                { heading: 'Séjour' },
                { label: 'Ouvrir la fiche', icon: 'external', href: '#fiche' },
                { label: 'Dupliquer', icon: 'copy', onSelect: () => setLast('Dupliquer') },
                { label: 'Envoyer la facture', icon: 'mail', disabled: true, onSelect: () => undefined },
                { label: 'Renvoyer la confirmation', icon: 'undo', onSelect: () => setLast('Renvoyer la confirmation') },
                { heading: 'Danger' },
                { label: 'Supprimer le séjour', icon: 'trash', danger: true, onSelect: () => setLast('Supprimer le séjour') },
              ]}
            />
          }
        />
      </Rows>
      <div className="ds-row">
        <Menu
          label="Télécharger le document"
          button="secondary"
          items={[
            { label: 'Markdown (.md)', icon: 'download', onSelect: () => setLast('Markdown') },
            { label: 'PDF (.pdf)', icon: 'download', onSelect: () => setLast('PDF') },
          ]}
        >
          <Icon name="download" />
          Télécharger
          <Icon name="down" size={16} />
        </Menu>
      </div>
    </Specimen>
  )
}

export function CopyDemo() {
  return (
    <Specimen title="Copier" note="Un lien de paiement, un code de bon cadeau : un clic, et le bouton dit « Copié »." code={'<CopyButton text="4S-K7QD-29XM" />'}>
      <div className="ds-row">
        <code className="ds-code">4S-K7QD-29XM</code>
        <CopyButton text="4S-K7QD-29XM" />
        <CopyButton text="https://app.les4sources.be/p/abc123" label="Copier le lien" />
      </div>
    </Specimen>
  )
}

export function CheckDemo() {
  const [done, setDone] = useState(false)
  return (
    <>
      <Specimen
        title="Une chose à faire"
        note="La case se coche sans attendre Rails ; elle revient en arrière s’il refuse. Dans un formulaire, prends plutôt la case carrée (« Champs »)."
        code={"<Check checked={done} label=\"Marquer « Tailler la haie » comme faite\" onToggle={(done) => sendVisit('patch', url, { … })} />"}
      >
        <div className={`ui-todo${done ? ' is-done' : ''}`}>
          <Check checked={done} label="Marquer « Tailler la haie » comme faite" onToggle={async (checked) => setDone(checked)} />
          <div className="ui-todo-m">
            <span className="ui-todo-t">Tailler la haie</span>
          </div>
        </div>
      </Specimen>
      <Specimen title="En grand" note="Sur la fiche de l’action." code={'<Check large … />'}>
        <Check large checked label="Rouvrir l’action" onToggle={async () => {}} />
      </Specimen>
      <Specimen title="Refusée" note="Coche : elle se décoche aussitôt." code={'onToggle={() => Promise.reject()}'}>
        <Check checked={false} label="Marquer comme faite (refusé)" onToggle={() => new Promise((_, reject) => setTimeout(reject, 600))} />
      </Specimen>
    </>
  )
}

const STAYS = ['Famille Dupont', 'Les Aventuriers', 'École du Bois']

export function SelectionDemo() {
  const [picked, setPicked] = useState<string[]>([])
  const toggle = (name: string) => setPicked(picked.includes(name) ? picked.filter((one) => one !== name) : [...picked, name])
  return (
    <>
      <Specimen
        title="Cocher, puis agir"
        note="Coche un séjour : la barre monte du bas de l’écran. Un geste impossible reste visible, désactivé, et dit pourquoi."
        code={'<SelectionBar items={…} onRemove={…} onClear={…}><Button small variant="primary">Fusionner</Button></SelectionBar>'}
      >
        {STAYS.map((name) => (
          <CheckboxField key={name} label={name} checked={picked.includes(name)} onChange={() => toggle(name)} />
        ))}
        <SelectionBar items={picked.map((name) => ({ id: name, label: name }))} onRemove={(name) => toggle(String(name))} onClear={() => setPicked([])}>
          <Button small variant="primary" disabled={picked.length < 2}>
            {picked.length < 2 ? 'Choisis-en deux pour fusionner' : `Fusionner ${picked.length} séjours`}
          </Button>
        </SelectionBar>
      </Specimen>
    </>
  )
}
