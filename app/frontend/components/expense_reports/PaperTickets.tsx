import { Code, Money, Notice } from '../ui'

export type PaperTicket = { number: string; label: string; amountCents: number }

// Les tickets remis sur papier (Michael, 2026-10-19) : quel numéro écrire sur
// chacun, et où les déposer. Tant que la compta n'a pas traité la note.
export function PaperTickets({ tickets }: { tickets: PaperTicket[] }) {
  if (tickets.length === 0) return null
  return (
    <Notice tone="todo" title="Tes tickets papier : numérote-les et dépose-les">
      <p>
        Écris sur chaque ticket le numéro de sa ligne. Dépose ensuite tous les tickets dans le bac <strong>« Admin »</strong>, attachés ensemble, dans la farde
        plastique à ton nom.
      </p>
      <ul>
        {tickets.map((ticket) => (
          <li key={ticket.number}>
            <Code>{ticket.number}</Code> {ticket.label} · <Money cents={ticket.amountCents} />
          </li>
        ))}
      </ul>
    </Notice>
  )
}
