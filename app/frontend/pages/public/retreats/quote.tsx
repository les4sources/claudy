import { Budget, Glyph, Questions } from '../../../components/retreats/parts'
import type { Estimate } from '../../../components/retreats/types'
import { formatCents } from '../../../utils/money'

type Props = {
  number: string
  validUntil: string
  expired: boolean
  requested: boolean
  email: string
  title: string
  dates: string
  group: string
  estimate: Estimate
  pdfPath: string
  requestPath: string
}

// Le devis enregistré : le PDF, et le chemin vers la demande de réservation.
export default function RetreatQuote({ number, validUntil, expired, requested, email, title, dates, group, estimate, pdfPath, requestPath }: Props) {
  return (
    <main className="mav is-thanks">
      <div className="mav-card">
        <span className="mav-done"><Glyph name="check" size={28} /></span>
        <h1 className="mav-f mav-h1">Votre devis {number}</h1>
        <p className="mav-intro">
          {expired
            ? `Ce devis n'est plus valable depuis le ${validUntil}. Rouvrez vos choix pour revoir le prix.`
            : `Il est valable jusqu'au ${validUntil}, et nous l'envoyons aussi à ${email}.`}
        </p>
        <div className="mav-actions">
          <a className="mav-btn" href={pdfPath} target="_blank" rel="noreferrer">Ouvrir le PDF</a>
          {!requested && <a className="mav-btn is-second" href={requestPath}>{expired ? 'Revoir mes choix' : 'Continuer vers ma demande de réservation'}</a>}
        </div>
        <section className="mav-sheet" aria-label="Récapitulatif de votre devis">
          <header>
            <h2>{title}</h2>
            <div className="mav-quote-h">
              <div><small>Dates</small><b>{dates}</b></div>
              <div><small>Groupe</small><b>{group}</b></div>
            </div>
          </header>
          <div className="mav-quote-b"><div><Budget estimate={estimate} /></div></div>
          <dl>
            <div><dt>Acompte à la confirmation</dt><dd>{formatCents(estimate.depositCents)}</dd></div>
            {estimate.cautionCents > 0 && <div><dt>Caution disc-golf</dt><dd>{formatCents(estimate.cautionCents)}, hors total</dd></div>}
          </dl>
        </section>
        <p className="mav-rush">
          {requested
            ? 'Votre demande de réservation est envoyée : nous vous répondons sous 72h ouvrées.'
            : 'Un devis ne bloque pas de dates. Elles sont à vous une fois la réservation confirmée et l’acompte versé.'}
        </p>
        <Questions />
      </div>
    </main>
  )
}
