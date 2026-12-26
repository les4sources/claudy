import { Dialog, Money, Stat, Stats, Status } from '../ui'
import type { AccountDetail } from './types'

// Ce qu'il y a derrière un montant du compte : un poste encore dû, ou un mois
// de la frise. Le même lettrage que la page, ligne par ligne.
export function DetailDialog({ detail, account, onClose }: { detail: AccountDetail | null; account: string; onClose: () => void }) {
  return (
    <Dialog open={detail !== null} onClose={onClose} over={account} title={detail?.title ?? ''} wide dirty={false}>
      {detail?.kind === 'poste' && <Poste detail={detail} />}
      {detail?.kind === 'month' && <Month detail={detail} />}
    </Dialog>
  )
}

function Poste({ detail }: { detail: Extract<AccountDetail, { kind: 'poste' }> }) {
  const many = detail.count > 1 ? 's' : ''
  return (
    <div className="ui-vd ui-ma-det">
      <p className="ui-vd-i">
        {detail.count} ligne{many} encore due{many}
        {detail.since && `, depuis le ${detail.since}`}.
      </p>
      {detail.months.map((month) => (
        <section className="ui-vd-g" key={month.label}>
          <header>
            <h3>{month.label}</h3>
            <Money cents={month.totalCents} strong />
          </header>
          <ul>
            {month.lines.map((line) => (
              <li key={line.key}>
                <span className="ui-vd-m">
                  <b>{line.label}</b>
                  {line.detail && <small>{line.detail}</small>}
                </span>
                <span className="ui-vd-d">{line.date}</span>
                <Money cents={line.amountCents} />
              </li>
            ))}
          </ul>
        </section>
      ))}
      <p className="ui-vd-total">
        <span>Total</span>
        <Money cents={detail.totalCents} strong />
      </p>
      <p className="ui-hint">
        Un règlement affecté à ce poste en éteint les lignes, des plus anciennes aux plus récentes. L’affectation se fait à la main depuis « À affecter ».
      </p>
    </div>
  )
}

function Month({ detail }: { detail: Extract<AccountDetail, { kind: 'month' }> }) {
  return (
    <div className="ui-vd ui-ma-det">
      <div>
        <Status kind={detail.status.shape} label={detail.status.label} />
      </div>
      <Stats label="Ce mois en chiffres">
        <Stat label="Facturé" value={<Money cents={detail.billedCents} />} />
        <Stat label="Réglé" value={<Money cents={detail.settledCents} />} />
        <Stat label="Reste" value={<Money cents={detail.remainingCents} />} />
      </Stats>
      <section className="ui-vd-g">
        <ul>
          {detail.lines.map((line) => (
            <li key={line.key}>
              <span className="ui-vd-m">
                <b>{line.label}</b>
                {line.detail && <small>{line.detail}</small>}
              </span>
              <span className="ui-vd-d">{line.date}</span>
              <span className="ui-ma-left">
                <Money cents={line.amountCents} />
                {line.remainingCents === 0 ? <Status kind="ok" label="Réglé" /> : <small>reste {<Money cents={line.remainingCents} />}</small>}
              </span>
            </li>
          ))}
        </ul>
      </section>
      <p className="ui-hint">
        Les règlements d’un poste en éteignent les lignes des plus anciennes aux plus récentes : un mois peut avoir été réglé par un virement arrivé plus
        tard. Quelques centimes restants comptent comme réglés.
      </p>
    </div>
  )
}
