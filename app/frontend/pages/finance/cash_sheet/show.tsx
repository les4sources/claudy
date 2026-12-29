// LA FEUILLE DE CAISSE d'un mois : la saisie en tête (elle se fait au bar, sur
// un téléphone), les lignes avec leur solde courant, la photo de la feuille
// papier. Rendu par `Finance::CashSheetController#show`.
import { Head, router, useForm } from '@inertiajs/react'
import { useState, type FormEvent } from 'react'

import { Amount, parts, type Part } from '../../../components/finance/Amount'
import { CashLineDialog, type EditableLine } from '../../../components/finance/CashLineDialog'
import { CashLineFields, cashLineParams, type Motif } from '../../../components/finance/CashLineFields'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { PeriodArrows } from '../../../components/finance/PeriodArrows'
import {
  ActionButton,
  Button,
  Card,
  Code,
  Disclosure,
  Empty,
  FormErrors,
  Icon,
  Money,
  Notice,
  PageHeader,
  Segmented,
  Stat,
  Stats,
  Table,
  type Column,
  type Segment,
} from '../../../components/ui'
import { centsToInput, isUnreadable, toCents } from '../../../utils/money'
import { keep } from '../../../utils/visits'

type Line = EditableLine & { notes: string | null; motif: string | null; accountCode: string | null; amountCents: number; balanceCents: number; urls: { entry: string } }

type Photo = { url: string; image: boolean; pdf: boolean; filename: string; attachedOn: string; by: string | null }

export type Sheet = {
  month: { value: string; label: string; closed: boolean; previousUrl: string; nextUrl: string }
  accountId: number
  accounts: Segment[]
  totals: { openingCents: number; incomingCents: number; outgoingCents: number; closingCents: number; openingDetail: string }
  rows: Line[]
  excluded: { id: number; date: string; label: string; reason: string }[]
  photo: Photo | null
  motifs: Motif[]
  urls: { create: string; counts: string; count: string; motifs: string; photo: string }
}

export type Props = { guide: GuideProps; sheet: Sheet | null; defaultDate: string; accountsUrl: string }

export default function Show({ guide, sheet, defaultDate, accountsUrl }: Props) {
  const [correcting, setCorrecting] = useState<Line | null>(null)

  if (!sheet) {
    return (
      <>
        <Head title="Caisse" />
        <PageHeader dense title="Caisse" />
        <Empty title="Aucune caisse active">
          La feuille de caisse écrit sur le compte de trésorerie de type « Caisse ». Crée-le dans <a href={accountsUrl}>le plan comptable</a>, ou lance{' '}
          <Code>rake finance:seed_cash_motifs</Code>.
        </Empty>
      </>
    )
  }

  const { month, totals, rows, urls } = sheet
  const lines = (sign: 1 | -1): Part[] => rows.filter((row) => row.amountCents * sign > 0).map((row) => [`${row.date} · ${row.label}`, row.amountCents * sign, { href: row.urls.entry }])
  const incoming = parts('Entrées', lines(1), month.label)
  const outgoing = parts('Sorties', lines(-1), month.label)
  const closing = parts('Solde de clôture', [['Solde d’ouverture', totals.openingCents, totals.openingDetail], ['Entrées', totals.incomingCents, incoming], ['Sorties', totals.outgoingCents, outgoing, 'minus']], month.label)
  const scope = { month: month.value, cash_account_id: sheet.accountId }

  return (
    <>
      <Head title={`Caisse, ${month.label}`} />
      <PageHeader
        dense
        title={`Caisse : ${month.label}`}
        actions={
          <>
            <PeriodArrows unit="Mois" previousUrl={month.previousUrl} nextUrl={month.nextUrl} />
            <Button variant="ghost" href={urls.motifs}>
              Motifs
            </Button>
            <Button variant="ghost" href={urls.counts}>
              Comptages
            </Button>
            <Button href={urls.count}>Compter la caisse</Button>
          </>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        {sheet.accounts.length > 0 && <Segmented label="Caisse" items={sheet.accounts} />}
        <Stats label={`Soldes de ${month.label}`}>
          <Stat label="Solde d’ouverture" value={<Amount cents={totals.openingCents} detail={totals.openingDetail} />} />
          <Stat label="Entrées" value={<Amount cents={totals.incomingCents} detail={incoming} />} />
          <Stat label="Sorties" value={<Amount cents={totals.outgoingCents} detail={outgoing} />} />
          <Stat label="Solde de clôture" value={<Amount cents={totals.closingCents} detail={closing} />} />
        </Stats>
        {month.closed ? (
          <Notice title="Mois arrêté">
            Les lignes de {month.label} sont en lecture seule. Une correction s’y fait par écriture, pas en réécrivant la feuille.
          </Notice>
        ) : (
          <NewLine key={month.value} sheet={sheet} defaultDate={defaultDate} scope={scope} />
        )}
        <Card title="Les lignes" badge={rows.length}>
          <Table
            caption={`Lignes de caisse de ${month.label}`}
            rows={rows}
            rowKey={(row) => row.id}
            columns={month.closed ? COLUMNS : [...COLUMNS, correctColumn(setCorrecting)]}
            empty={<Empty>Aucune ligne pour ce mois.</Empty>}
            totals={{ label: 'Solde de clôture', values: { balance: <Amount cents={totals.closingCents} detail={closing} strong /> } }}
          />
        </Card>
        {sheet.excluded.length > 0 && (
          <Disclosure summary="Lignes retirées, et pourquoi" count={sheet.excluded.length}>
            <ul className="ui-bk-tasks">
              {sheet.excluded.map((line) => (
                <li key={line.id}>
                  {line.date} · <s>{line.label}</s> · {line.reason}
                </li>
              ))}
            </ul>
          </Disclosure>
        )}
        <PaperSheet month={month.label} photo={sheet.photo} url={urls.photo} />
      </div>
      {correcting && (
        <CashLineDialog
          key={correcting.id}
          line={correcting}
          motifs={sheet.motifs.filter((motif) => motif.active || motif.value === correcting.fields.motifId)}
          scope={scope}
          onClose={() => setCorrecting(null)}
        />
      )}
    </>
  )
}

const TONES = { in: 'is-in', out: 'is-out', both: '' }

// La saisie prend la couleur du sens de son motif (Michael, 2026-11-12) : vert
// une entrée, rouge une sortie, neutre sans motif. La date reste d'une ligne à
// l'autre, le reste se vide.
function NewLine({ sheet, defaultDate, scope }: { sheet: Sheet; defaultDate: string; scope: Record<string, string | number> }) {
  const form = useForm({ entryDate: defaultDate, amount: '', motifId: '', label: '', notes: '' })
  const motif = sheet.motifs.find((choice) => choice.value === form.data.motifId)

  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (isUnreadable(form.data.amount)) return
    form.transform((all) => ({ ...scope, cash_line: cashLineParams(all, centsToInput(toCents(all.amount))) }))
    form.post(sheet.urls.create, { ...keep, onSuccess: () => form.reset('amount', 'motifId', 'label', 'notes') })
  }

  return (
    <form className={`ui-bk-line ${motif ? TONES[motif.direction] : ''}`} onSubmit={submit} aria-label="Nouvelle ligne de caisse">
      <FormErrors errors={form.errors as Record<string, string | undefined>} labels={{ base: 'La ligne' }} />
      <div className="ui-bk-line-f">
        <CashLineFields
          line={form.data}
          motifs={sheet.motifs.filter((choice) => choice.active)}
          onChange={(change) => form.setData((before) => ({ ...before, ...change }))}
        />
        <Button type="submit" variant="primary" loading={form.processing}>
          Ajouter
        </Button>
      </div>
      <p className="ui-hint">Le sens vient du motif : « Bar » fait entrer (fond vert), « Volontariat » fait sortir (fond rouge). Pas de signe à taper.</p>
    </form>
  )
}

// La photo de la feuille tenue au bar, une par mois, pour référence. Elle ne
// passe aucune écriture : elle se joint aussi à un mois arrêté.
function PaperSheet({ month, photo, url }: { month: string; photo: Photo | null; url: string }) {
  const [sending, setSending] = useState(false)
  const send = (file?: File) => {
    if (!file) return
    router.post(url, { photo: file }, { ...keep, onStart: () => setSending(true), onFinish: () => setSending(false) })
  }
  const picker = (
    <label className="ui-btn ui-bk-file" aria-busy={sending || undefined}>
      {photo ? 'Remplacer' : 'Joindre la photo'}
      <input
        type="file"
        className="ui-sr"
        accept="image/*,application/pdf"
        onChange={(event) => {
          send(event.target.files?.[0])
          event.target.value = ''
        }}
      />
    </label>
  )

  return (
    <Card title={`Feuille papier de ${month}`}>
      <div className="ui-bk-inline">
        {photo ? (
          <>
            <a className="ui-bk-photo" href={photo.url} target="_blank" rel="noopener" title="Ouvrir la feuille en grand">
              {photo.image ? <img src={photo.url} alt={`Feuille papier de caisse de ${month}`} /> : <Icon name="files" size={24} />}
            </a>
            <p className="ui-body ui-bk-grow">
              {photo.filename}
              <small className="ui-xp-sub">
                Jointe le {photo.attachedOn}
                {photo.by && ` par ${photo.by}`}
              </small>
            </p>
            <span className="ui-bk-gestures">
              <Button href={photo.url} external>
                Voir
              </Button>
              {picker}
              <ActionButton
                variant="ghost"
                method="delete"
                href={url}
                confirm={{ title: 'Retirer la photo ?', text: `La feuille papier de ${month} ne sera plus jointe.`, confirmLabel: 'Retirer', danger: true }}
              >
                Retirer
              </ActionButton>
            </span>
          </>
        ) : (
          <>
            <p className="ui-body ui-bk-grow">
              Joins la photo (ou le PDF) de la feuille tenue au bar : elle reste ici pour compléter et vérifier les lignes du mois.
            </p>
            {picker}
          </>
        )}
      </div>
    </Card>
  )
}

const COLUMNS: Column<Line>[] = [
  {
    key: 'label',
    label: 'Libellé',
    render: (row) => (
      <>
        <span className="ui-row-t">{row.label}</span>
        {row.notes && <small className="ui-xp-sub">{row.notes}</small>}
      </>
    ),
  },
  { key: 'date', label: 'Date', mobile: 'bare', render: (row) => row.date },
  {
    key: 'motif',
    label: 'Motif',
    mobile: 'bare',
    render: (row) => (
      <>
        {row.motif ?? '—'} {row.accountCode && <Code>{row.accountCode}</Code>}
      </>
    ),
  },
  { key: 'amount', label: 'Montant', align: 'right', mobile: 'aside', render: (row) => <Money cents={row.amountCents} signed /> },
  { key: 'balance', label: 'Solde', align: 'right', render: (row) => <Money cents={row.balanceCents} /> },
]

const correctColumn = (onCorrect: (line: Line) => void): Column<Line> => ({
  key: 'actions',
  label: 'Corriger',
  align: 'right',
  actions: true,
  render: (row) => (
    <Button small variant="ghost" onClick={() => onCorrect(row)}>
      Corriger
    </Button>
  ),
})
