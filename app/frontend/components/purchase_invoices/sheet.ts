import type { SelectOption, StatusKind } from '../ui'
import type { PieceDocument } from './Piece'

export type Related = { id: number; name: string; date: string; cents: number; status: string; url: string }
export type CashLine = { id: number; title: string; url: string; amountCents: number; counterparty: string | null; detail: string }

// Ce que `Bookkeeping::PurchaseInvoiceSheetProps` dit d'une facture d'achat.
export type InvoiceSheet = {
  invoice: {
    id: number
    title: string
    stage: 'to_process' | 'to_validate' | 'to_pay' | 'paid' | 'member_paid' | 'disputed'
    status: { kind: StatusKind; label: string }
    creditNote: boolean
    totalCents: number
    supplier: string
    number: string | null
    entity: string
    issuedOn: string
    dueOn: string | null
    paymentReference: string | null
    settled: { via: 'bank' | 'cash' | 'direct_debit' | 'offset'; label: string; on: string | null } | null
    notes: string | null
    frozen: boolean
    editable: boolean
    validationTeam: string | null
    canValidate: boolean
    paidOn: string | null
    remainingCents: number
    creditedInvoice: Related | null
    creditNotes: Related[]
  }
  alerts: {
    doubleSignatureCents: number | null
    disputed: { reason: string; by: string | null } | null
    validated: { by: string | null; at: string } | null
    missingVat: boolean
    duplicates: (Related & { number: string | null; reason: string })[]
  }
  balance: { allocatedCents: number; remainingCents: number; creditedCents: number; imputedCents: number | null } | null
  lines: {
    rows: { id: number; account: string; label: string | null; team: string | null; amountCents: number; netCents: number; vatRate: number | null }[]
    cents: number
    missingCents: number
  }
  journalEntry: { reference: string; date: string; url: string; postedOn: string | null } | null
  document: PieceDocument | null
  // null = aucune ligne du relevé n'est attendue ; vide = pas encore arrivée.
  bank: CashLine[] | null
  orphanPayments: CashLine[]
  transfer: { iban: string | null; communication: string; cashAccounts: SelectOption[]; supplierUrl: string; dueOn: string } | null
  member: { humans: SelectOption[]; lines: SelectOption[] } | null
  settlingReports: { id: number; human: string | null; title: string; status: string; url: string }[]
  unpost: { refusal: string | null } | null
  versions: { id: number; label: string; at: string; author: string | null; status: string | null }[]
  // La personne écrit en Comptabilité ; un membre du pôle ne fait que trancher.
  editor: boolean
  // Elle ne lit que la comptabilité d’une structure : ni gestes, ni échanges.
  reader?: boolean
  urls: Record<
    | 'index'
    | 'edit'
    | 'submit'
    | 'dispute'
    | 'reopen'
    | 'validateByTeam'
    | 'payInCash'
    | 'paidByMember'
    | 'unpost'
    | 'linkPayment'
    | 'recordBankPayment'
    | 'unsettle'
    | 'declareSettlement'
    | 'replaceDocument',
    string
  > & { recurring: string | null }
}
