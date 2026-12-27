import { useState } from 'react'

import { formatCents } from '../../utils/money'
import { ActionButton, Card, Code, CopyButton, Facts, Money, Notice, SearchableSelect, type Fact } from '../ui'
import type { CashLine, InvoiceSheet } from './sheet'

// LE PAIEMENT : ce qui est réglé, ce qui reste, et la ligne de banque qui la
// solde si elle est déjà là. Payer est un rapprochement, jamais une case.
export function Payment({ sheet }: { sheet: InvoiceSheet }) {
  const { invoice, balance, bank, orphanPayments, transfer, editor, urls } = sheet
  if (!balance) return null
  const { settled, creditNote } = invoice
  return (
    <Card title={creditNote ? 'Le remboursement' : 'Le paiement'}>
      <div className="ui-stack">
        <Facts items={figures(sheet)} />
        {invoice.stage === 'to_pay' && creditNote && (
          <p className="ui-hint">Le fournisseur nous doit ce montant. Son virement se rapproche depuis « À affecter » : Claudy le propose quand l’IBAN ou le montant correspondent.</p>
        )}
        {bank && settled && (
          <Notice title={settled.via === 'direct_debit' ? `Domiciliée : prélèvement prévu le ${settled.on}` : `Réglée par la banque le ${settled.on}`}>
            {settled.via === 'direct_debit'
              ? 'Pas de virement à faire : elle n’ira pas dans le fichier SEPA. Elle passe « Payée » quand la ligne du relevé y est rapprochée, ici ou depuis « À affecter ».'
              : 'Elle n’est ni dans « À payer » ni dans le fichier de virements. Elle passe « Payée » quand la ligne du relevé y est rapprochée, ici ou depuis « À affecter ».'}
            {bank.length === 0 && ' Aucune ligne de ce montant pour l’instant : elle arrivera avec le prochain import.'}
          </Notice>
        )}
        {bank && bank.length > 0 && <Found lines={bank} editor={editor} href={urls.recordBankPayment} param="cash_entry_id" button="C’est ce paiement" />}
        {invoice.stage === 'to_pay' && settled?.via === 'offset' && (
          <Notice tone="todo" title={`Réglée par compensation le ${settled.on}`}>
            Éteinte avec d’autres dettes, sans mouvement d’argent. La dette reste au 440000 tant que l’écriture de compensation n’est pas passée : à justifier avec la comptable.
          </Notice>
        )}
        {orphanPayments.length > 0 && (
          <div>
            <Notice tone="todo" title="Déjà payée ?">
              Cette sortie est affectée au 440000 sans facture. La relier solde la facture, sans repayer ni rien ajouter au grand livre.
            </Notice>
            <Found lines={orphanPayments} editor={editor} href={urls.linkPayment} param="allocation_id" button="Relier ce paiement" />
          </div>
        )}
        {transfer && <Transfer sheet={sheet} transfer={transfer} />}
      </div>
    </Card>
  )
}

function figures({ invoice, balance }: InvoiceSheet): Fact[] {
  if (!balance) return []
  const rest = <Money cents={balance.remainingCents} strong />
  if (invoice.creditNote) {
    return [
      ...(balance.imputedCents !== null ? [{ label: 'Imputé sur la facture', value: <Money cents={balance.imputedCents} /> }] : []),
      { label: 'Remboursé', value: <Money cents={balance.allocatedCents} /> },
      { label: 'Reste à rembourser', value: rest },
    ]
  }
  return [
    ...(balance.creditedCents > 0 ? [{ label: 'Notes de crédit', value: <Money cents={-balance.creditedCents} /> }] : []),
    { label: 'Rapproché', value: <Money cents={balance.allocatedCents} /> },
    { label: 'Reste dû', value: rest },
  ]
}

// Les lignes de banque qui peuvent être ce paiement : un humain clique, rien ne
// se rapproche tout seul.
function Found({ lines, editor, href, param, button }: { lines: CashLine[]; editor: boolean; href: string; param: string; button: string }) {
  return (
    <>
      {lines.map((line) => (
        <div key={line.id} className="ui-bk-found">
          <div>
            <a className="ui-row-t" href={line.url}>
              {line.title}
            </a>
            <div className="ui-xp-sub">
              {[formatCents(line.amountCents), line.counterparty].filter(Boolean).join(' · ')}
              <br />
              {line.detail}
            </div>
          </div>
          {editor && (
            <ActionButton small variant="primary" href={href} data={{ [param]: line.id }}>
              {button}
            </ActionButton>
          )}
        </div>
      ))}
    </>
  )
}

// L'IBAN et la communication se COPIENT : une faute de frappe sur un IBAN envoie
// l'argent ailleurs. En espèces, le bouton crée une vraie sortie de caisse.
function Transfer({ sheet: { invoice, editor, urls }, transfer }: { sheet: InvoiceSheet; transfer: NonNullable<InvoiceSheet['transfer']> }) {
  const { iban, communication, cashAccounts, supplierUrl } = transfer
  const [cashAccount, setCashAccount] = useState(String(cashAccounts[0]?.value ?? ''))
  return (
    <>
      <Facts
        items={[
          {
            label: 'IBAN',
            value: iban ? (
              <>
                <Code>{iban}</Code> <CopyButton text={iban} label="Copier l’IBAN" />
              </>
            ) : (
              <>
                Pas d’IBAN sur ce tiers : le virement ne peut pas partir. {editor && <a href={supplierUrl}>Le renseigner</a>}
              </>
            ),
          },
          {
            label: 'Communication',
            value: (
              <>
                <Code>{communication}</Code> <CopyButton text={communication} label="Copier la communication" />
              </>
            ),
          },
        ]}
      />
      {invoice.settled?.via === 'cash' && <Notice tone="todo">Déclarée payée en espèces, mais la sortie de caisse n’a pas pu se créer seule : clique « Payée en caisse ».</Notice>}
      {editor && (
        <div className="ui-bk-inline">
          {/* Plusieurs caisses : on dit de laquelle l'argent sort. */}
          {cashAccounts.length > 1 && <SearchableSelect label="Quelle caisse ?" options={cashAccounts} value={cashAccount} onChange={setCashAccount} />}
          <ActionButton
            href={urls.payInCash}
            data={cashAccounts.length > 1 ? { cash_account_id: cashAccount } : {}}
            confirm={{
              title: `Sortir ${formatCents(invoice.remainingCents)} de la caisse ?`,
              text: 'Seulement si l’argent sort réellement de la caisse. Un virement se rapproche depuis « À affecter ».',
              confirmLabel: 'Payée en caisse',
            }}
          >
            Payée en caisse
          </ActionButton>
        </div>
      )}
    </>
  )
}
