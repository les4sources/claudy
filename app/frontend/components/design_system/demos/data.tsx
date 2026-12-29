import { useState } from 'react'

import {
  Avatar,
  AvatarStack,
  Badge,
  Button,
  Empty,
  Gallery,
  Menu,
  Money,
  Notice,
  Pagination,
  ProgressBar, SplitBar,
  Row,
  Rows,
  Skeleton,
  Status,
  Steps,
  Table,
  type Column,
} from '../../ui'
import { Amount, parts } from '../../finance/Amount'
import { STAY_STATUS, STAY_TYPES, PEOPLE, PHOTOS, STAYS, type StayRow } from '../fixtures'
import { dsHref } from '../href'
import { Rules, Specimen, Variant, Variants } from '../Specimen'
import type { DsProps } from '../types'

const SORTERS: Record<string, (a: StayRow, b: StayRow) => number> = {
  nom: (a, b) => a.name.localeCompare(b.name, 'fr'),
  arrivee: (a, b) => a.arrival.localeCompare(b.arrival),
  total: (a, b) => a.totalCents - b.totalCents,
}

export function stayColumns(withActions: boolean): Column<StayRow>[] {
  const columns: Column<StayRow>[] = [
    { key: 'name', label: 'Séjour', sortKey: 'nom', render: (row) => <a href="#">{row.name}</a> },
    { key: 'type', label: 'Type', mobile: 'bare', render: (row) => <Badge>{STAY_TYPES[row.type]}</Badge> },
    { key: 'arrival', label: 'Arrivée', sortKey: 'arrivee', render: (row) => `${row.arrivalLabel} · ${row.nights}\u00a0nuit${row.nights > 1 ? 's' : ''}` },
    { key: 'status', label: 'Statut', mobile: 'bare', render: (row) => <Status kind={row.status} label={STAY_STATUS[row.status]} /> },
    { key: 'total', label: 'Total', align: 'right', mobile: 'aside', sortKey: 'total', render: (row) => <Money cents={row.totalCents} /> },
    { key: 'paid', label: 'Payé', align: 'right', render: (row) => <Money cents={row.paidCents} /> },
  ]
  if (withActions) {
    columns.push({
      key: 'actions',
      label: 'Actions',
      actions: true,
      render: (row) => (
        <Menu
          label={`Actions pour ${row.name}`}
          items={[
            { label: 'Ouvrir la fiche', onSelect: () => undefined },
            { label: 'Dupliquer', onSelect: () => undefined },
            { label: 'Annuler le séjour', danger: true, onSelect: () => undefined },
          ]}
        />
      ),
    })
  }
  return columns
}

export function TablesDemo({ props }: { props: DsProps }) {
  const { tri, sens } = props.query
  const sorter = SORTERS[tri] ?? SORTERS.arrivee
  const rows = [...STAYS.slice(0, 8)].sort((a, b) => (sens === 'desc' ? -sorter(a, b) : sorter(a, b)))
  const total = rows.reduce((sum, row) => sum + row.totalCents, 0)
  const paid = rows.reduce((sum, row) => sum + row.paidCents, 0)
  return (
    <>
      <Specimen
        title="Tableau triable, totaux, actions par ligne"
        note="Clique un en-tête : Rails trie (l’adresse garde le tri), un second clic inverse le sens. S’il est trop large, il défile et la première colonne reste visible. Sur téléphone, chaque ligne devient une carte de trois lignes au plus (`mobile` range les colonnes) et le tri passe dans une liste."
        code={'<Table columns={columns} rows={rows} rowKey={(r) => r.id} sort={{ key, direction, hrefFor }} totals={{ label, values }} />'}
        plain
      >
        <div className="ui-card ds-pad">
          <Table
            columns={stayColumns(true)}
            rows={rows}
            rowKey={(row) => row.id}
            caption="Séjours de janvier"
            sort={{ key: tri || 'arrivee', direction: sens, hrefFor: (key, direction) => dsHref('tableaux', { tri: key, sens: direction }) }}
            totals={{
              label: `Total des ${rows.length} séjours`,
              values: { total: <Money cents={total} strong />, paid: <Money cents={paid} strong /> },
            }}
          />
        </div>
      </Specimen>
      <Specimen
        title="Lignes rangées par mois"
        note="Une longue liste déjà triée se coupe par un intertitre, qui s’écrit quand il change."
        code={'<Table … group={(row) => row.month} />'}
        plain
      >
        <div className="ui-card ds-pad">
          <Table columns={stayColumns(false)} rows={STAYS.slice(5, 10)} rowKey={(row) => row.id} caption="Séjours par mois" group={(row) => row.arrivalLabel.replace(/^\d+ /, '')} />
        </div>
      </Specimen>
      <Specimen title="Tableau vide" note="Jamais un tableau vide : une phrase, et l’action qui fait sortir du vide." plain>
        <Table
          columns={stayColumns(false)}
          rows={[]}
          rowKey={(row) => row.id}
          empty={
            <Empty title="Aucun séjour en janvier" action={<Button variant="primary" icon="plus">Nouveau séjour</Button>}>
              Les demandes arrivent ici dès qu’un client réserve en ligne.
            </Empty>
          }
        />
      </Specimen>
      <Rules
        dos={['En première colonne, ce qui nomme la ligne : elle reste visible au défilement.', 'Montants alignés à droite, chiffres tabulaires.', 'Le chiffre qui compte en `mobile: "aside"` ; un statut ou une étiquette en `bare` ; ce qui ne sert qu’au bureau en `hide`.', 'Les actions rares d’une ligne dans le menu ⋯ ; l’action fréquente en bouton.', 'Plus de 25 lignes : pagination ou filtres.']}
        donts={['Un tableau pour 3 éléments : des lignes (Rows) suffisent.']}
      />
    </>
  )
}

export function RowsDemo() {
  return (
    <>
      <Specimen title="Lignes" note="Pictogramme à la teinte de sa famille (séjour, table, activité, argent ; neutre pour le reste), titre (lien vers la fiche), une ou deux sous-lignes, le statut dessous ; à droite, un montant ou une action." code={'<Row icon="bed" title="…" href="#" sub={["…"]} status={<Status … />} />'}>
        <Rows>
          <Row icon="bed" title="Famille Dupont" href="#" sub={['Gîte · du 8 au 10 janvier', 'Arrivée vers 17h']} status={<Status kind="ok" label="Confirmé" />} />
          <Row icon="utensils" title="Repas du samedi soir" sub={['24 couverts · Stéphanie']} status={<Status kind="todo" label="À confirmer" />} />
          <Row icon="compass" title="Balade avec les ânes" sub={['Dimanche à 10h · 8 personnes']} status={<Status kind="ok" label="Confirmé" />} />
          <Row icon="receipt" title="Note de frais de Camille" href="#" sub={['3 lignes']} aside={<span className="ui-row-amt">86,40 €</span>} />
          <Row icon="users" title="Rassemblement du lundi" sub={['12 points à l’ordre du jour']} aside={<Button small>Ouvrir</Button>} />
        </Rows>
      </Specimen>
      <Specimen title="Avec une heure, une personne" note="Dans une journée, l’heure passe devant (le pictogramme s’efface sur téléphone). Pour des gens, l’avatar remplace le pictogramme." code={'<Row time={{ at: "16h", note: "Arrivée" }} icon="in" … /> · <Row lead={<Avatar … />} … />'}>
        <Rows>
          <Row time={{ at: '11h', note: 'Départ' }} icon="out" title="Atelier céramique" href="#" sub={['Salle de séminaire · 12 pers.']} />
          <Row time={{ at: '16h', note: 'Arrivée' }} icon="in" title="Famille Dupont" href="#" sub={['Gîte · 2 nuits · 6 pers.']} status={<Status kind="ok" label="Confirmé" />} />
          <Row lead={<Avatar person={PEOPLE[0]} />} title={PEOPLE[0].name} sub={['Veille de nuit · a le téléphone']} />
        </Rows>
      </Specimen>
      <Specimen title="Toute la ligne ouvre" note="Une file de choses à traiter : la ligne entière est le lien, le chevron le dit. Pas de bouton dedans." code={'<Row whole href="…" title="…" />'}>
        <Rows>
          <Row whole href="#" title="2 demandes de séjour sans réponse" sub={['la plus ancienne depuis le 4 janvier']} />
          <Row whole href="#" icon="receipt" title="1 note de frais en cours" sub={['pas encore vue par la compta']} />
        </Rows>
      </Specimen>
      <Rules dos={['La couleur du pictogramme vient de sa famille : rien à régler sur l’écran.', 'Une ligne = une chose, son titre mène à sa fiche.', 'Deux sous-lignes au plus.']} />
    </>
  )
}

const OLD_HELPERS: [string, string][] = [
  ['stay_status_badge, preconfirmed_badge', 'Status : wait · pre · ok · no'],
  ['invoice_status_badge, purchase_invoice_badge', 'Status : todo (à valider) · ok (payée) · no (refusée)'],
  ['prestation_badge', 'Status : wait · todo · ok · no'],
  ['booking_source_badge (Airbnb, Booking)', 'Badge neutre ou bleu'],
  ['team_badge, lodging_badge, category_badge', 'Badge neutre ou teal'],
]

export function StatusDemo() {
  return (
    <>
      <Specimen title="Statuts : une forme et un mot" note="Six états, pas un de plus. La forme se lit sans la couleur (daltonisme, impression en noir)." code={'<Status kind="ok" label="Confirmé" />'}>
        <Variants>
          <Variant label="wait · en attente">
            <Status kind="wait" label="En attente" />
          </Variant>
          <Variant label="pre · en cours">
            <Status kind="pre" label="Pré-confirmé" />
          </Variant>
          <Variant label="todo · à faire">
            <Status kind="todo" label="À valider" />
          </Variant>
          <Variant label="ok · fait">
            <Status kind="ok" label="Confirmé" />
          </Variant>
          <Variant label="no · refusé">
            <Status kind="no" label="Annulé" />
          </Variant>
          <Variant label="off · éteint">
            <Status kind="off" label="Archivé" />
          </Variant>
        </Variants>
      </Specimen>
      <Specimen title="Étiquettes : une catégorie, pas un état" note="Le type, l’origine, le pôle. Un ton, sans forme." code={'<Badge tone="blue">Booking</Badge>'}>
        <Variants>
          <Variant label="neutral">
            <Badge>Gîte</Badge>
          </Variant>
          <Variant label="teal">
            <Badge tone="teal">Fondation</Badge>
          </Variant>
          <Variant label="blue">
            <Badge tone="blue">Booking</Badge>
          </Variant>
          <Variant label="green">
            <Badge tone="green">Bio</Badge>
          </Variant>
          <Variant label="yellow">
            <Badge tone="yellow">Nouveau</Badge>
          </Variant>
          <Variant label="red">
            <Badge tone="red">Litige</Badge>
          </Variant>
          <Variant label="stay">
            <Badge tone="stay">Séjour</Badge>
          </Variant>
          <Variant label="table">
            <Badge tone="table">Repas</Badge>
          </Variant>
          <Variant label="activity">
            <Badge tone="activity">Activité</Badge>
          </Variant>
          <Variant label="money">
            <Badge tone="money">Bon cadeau</Badge>
          </Variant>
        </Variants>
      </Specimen>
      <Specimen title="Ce que ça remplace" note="Les 42 helpers *_badge des vues Slim se ramènent à ces deux blocs." plain>
        <div className="ui-card ds-pad">
          <Table
            columns={[
              { key: 'old', label: 'Aujourd’hui (Slim)', render: (row: [string, string]) => <code>{row[0]}</code> },
              { key: 'new', label: 'Demain (React)', render: (row: [string, string]) => row[1] },
            ]}
            rows={OLD_HELPERS}
            rowKey={(row) => row[0]}
          />
        </div>
      </Specimen>
    </>
  )
}

const RESULT = 425000
const REVENUE = parts('Produits', [['Hébergements', 945000], ['Repas', 300000]])

export function MoneyDemo() {
  return (
    <>
      <Specimen title="Montants" note="Toujours « 1 234,50 € » (format belge), chiffres alignés. Avec le sens, l’entrée est verte et la sortie rouge ; zéro reste discret." code={'<Money cents={123450} /> · <Money cents={-4200} signed />'}>
        <Variants>
          <Variant label="simple">
            <Money cents={123450} />
          </Variant>
          <Variant label="total (strong)">
            <Money cents={1245000} strong />
          </Variant>
          <Variant label="entrée (signed)">
            <Money cents={24000} signed />
          </Variant>
          <Variant label="sortie (signed)">
            <Money cents={-8420} signed />
          </Variant>
          <Variant label="zéro">
            <Money cents={0} />
          </Variant>
        </Variants>
      </Specimen>
      <Specimen
        title="Un montant qui s’ouvre"
        note="En Comptabilité, une somme se clique : la fenêtre donne ce qui la compose, et on descend jusqu’à l’écriture. Le détail vient d’une adresse de Rails (Bookkeeping::Details) ou des lignes déjà à l’écran (parts). Un écart entre les deux se dit."
        code={'<Amount cents={row.debitCents} detail={column(row.detail, "debit")} />\n<Amount cents={total} detail={parts("Total", rows.map((row) => [row.name, row.cents, row.detail]))} />'}
      >
        <Variants>
          <Variant label="somme à ouvrir">
            <Amount cents={RESULT} detail={parts('Résultat', [['Produits', 1245000, REVENUE], ['Charges', 820000, null, 'minus']])} strong />
          </Variant>
          <Variant label="dans une phrase">
            <span>
              dont <Amount cents={1245000} detail={REVENUE} /> de produits
            </span>
          </Variant>
          <Variant label="zéro : rien à ouvrir">
            <Amount cents={0} detail={REVENUE} />
          </Variant>
        </Variants>
      </Specimen>
      <Rules dos={['Les montants viennent en centimes de Rails ; React ne fait que les écrire.', 'En Comptabilité, toute somme passe par Amount avec son détail.']} donts={['Recalculer un total dans React : Rails le donne.']} />
    </>
  )
}

export function AvatarsDemo() {
  return (
    <>
      <Specimen title="Avatars ronds" note="La photo de la personne, sinon ses initiales sur une teinte. Toujours ronds." code={'<Avatar person={p} /> · <AvatarStack people={…} small />'}>
        <Variants>
          {PEOPLE.slice(0, 5).map((person) => (
            <Variant key={person.id} label={`teinte ${person.tone}`}>
              <Avatar person={person} />
            </Variant>
          ))}
          <Variant label="petit">
            <Avatar person={PEOPLE[5]} small />
          </Variant>
          <Variant label="pile">
            <AvatarStack people={PEOPLE.slice(0, 4)} />
          </Variant>
          <Variant label="pile, petite">
            <AvatarStack people={PEOPLE.slice(4, 9)} small />
          </Variant>
        </Variants>
      </Specimen>
    </>
  )
}

export function StatesDemo() {
  return (
    <>
      <Specimen title="Vide, forme courte" note="Dans une carte ou une liste : une phrase." code={'<Empty>Rien à valider aujourd’hui.</Empty>'}>
        <Empty>Rien à valider aujourd’hui.</Empty>
      </Specimen>
      <Specimen title="Vide, forme pleine" note="Une page ou une liste entière : la fenêtre du logo, éteinte (personne n’attend), titre, phrase, et l’action qui fait sortir du vide." code={'<Empty title="…" action={…}>…</Empty>'}>
        <Empty title="Aucun document ici" action={<Button variant="primary" icon="upload">Déposer un fichier</Button>}>
          Glisse un PDF ou une photo ; il sera rangé dans ce dossier.
        </Empty>
      </Specimen>
      <Specimen title="Chargement" note="Des lignes grises à la forme du contenu, jamais un écran blanc." code={'<Skeleton lines={4} />'}>
        <Skeleton lines={4} />
      </Specimen>
      <Specimen title="Erreur" note="Ce qui s’est passé et quoi faire, avec l’action pour réessayer." code={'<Notice tone="no" title="…" action={…}>…</Notice>'}>
        <Notice tone="no" title="La liste n’a pas pu se charger" action={<Button small>Réessayer</Button>}>
          La connexion a coupé. Ce que tu as tapé est gardé.
        </Notice>
      </Specimen>
    </>
  )
}

export function PaginationDemo({ props }: { props: DsProps }) {
  const perPage = 4
  const pages = Math.ceil(STAYS.length / perPage)
  const page = Math.min(props.query.page, pages)
  const rows = STAYS.slice((page - 1) * perPage, page * perPage)
  return (
    <Specimen title="Pagination" note="Chaque page est une adresse (?page=3). Clique pour essayer." code={'<Pagination page={3} pages={6} total={24} perPage={4} hrefFor={(n) => …} />'}>
      <Rows>
        {rows.map((row) => (
          <Row key={row.id} icon="calendar" title={row.name} sub={[`${row.arrivalLabel} · ${STAY_TYPES[row.type]}`]} status={<Status kind={row.status} label={STAY_STATUS[row.status]} />} />
        ))}
      </Rows>
      <Pagination page={page} pages={pages} total={STAYS.length} perPage={perPage} hrefFor={(n) => dsHref('pagination', { page: n })} />
    </Specimen>
  )
}

export function ProgressDemo() {
  return (
    <>
      <Specimen title="Barre d’avancement" note="Une part d’un tout, avec sa phrase." code={'<ProgressBar label="Actions faites" value={12} max={20} text="12 sur 20" />'}>
        <div className="ui-form">
          <ProgressBar label="Actions du cycle" value={12} max={20} text="12 actions faites sur 20" />
          <ProgressBar label="Acompte" value={240} max={800} tone="yellow" text="240 € reçus sur 800 €" />
          <ProgressBar label="Budget" value={1150} max={1000} tone="red" text="Budget dépassé de 150 €" />
        </div>
      </Specimen>
      <Specimen title="Répartition" note="Un tout partagé entre plusieurs issues, avec sa légende. Un segment vide ne s’affiche pas." code={'<SplitBar label="Heures du cycle" segments={[{ label, value, text, tone }]} />'}>
        <SplitBar
          label="Heures du cycle"
          segments={[
            { label: 'Fait', value: 22, text: '22h', tone: 'green' },
            { label: 'Passé au suivant', value: 8, text: '8h', tone: 'yellow' },
            { label: 'Abandonné', value: 3, text: '3h', tone: 'grey' },
            { label: 'Encore en jeu', value: 6, text: '6h', tone: 'striped' },
          ]}
        />
      </Specimen>
      <Specimen title="Étapes" note="Faites, en cours, à venir." code={'<Steps label="Rassemblement" steps={[{ label, state }]} />'}>
        <Steps
          label="Rassemblement"
          steps={[
            { label: 'Informations', state: 'done' },
            { label: 'Triage', state: 'done' },
            { label: 'Décisions', state: 'now' },
            { label: 'Atelier', state: 'todo' },
          ]}
        />
      </Specimen>
    </>
  )
}

export function GalleryDemo() {
  const [kept, setKept] = useState(PHOTOS)
  return (
    <>
      <Specimen title="Galerie" note="Vignettes carrées ; un clic ouvre la photo en grand, précédente et suivante dans la fenêtre." code={'<Gallery label="Photos du séjour" photos={photos} />'}>
        <Gallery label="Photos du domaine" photos={PHOTOS} />
      </Specimen>
      <Specimen
        title="Galerie d’une fiche"
        note="`cover` : la première en grand. `onRemove` : une croix sur chacune ; l’écran demande confirmation."
        code={'<Gallery cover label="Photos" photos={photos} onRemove={ask} />'}
      >
        <Gallery cover label="Photos de la fiche" photos={kept} onRemove={(photo) => setKept(kept.filter((other) => other.id !== photo.id))} />
      </Specimen>
    </>
  )
}

