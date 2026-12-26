// SITUATION FINANCIÈRE (Michael, 2026-11-12) : la page des administrateurs,
// lisible par n'importe quel Sourcier, comptable ou pas. Les structures côte à
// côte, une colonne chacune, sur trois horizons, puis ce qu'il faut trancher
// ensemble. `?entity=` zoome sur une seule structure et ouvre le détail.
// Rendu par `Finance::SituationController#show` (`Situation::PageProps`).
import { Head } from '@inertiajs/react'
import { useState, type CSSProperties, type ReactNode } from 'react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { DetailDialog, type AskedDetail } from '../../../components/situation/DetailDialog'
import { LaterCard, SoonCard, TodayCard } from '../../../components/situation/HealthCards'
import type { DetailPart, Health, Signal, VerdictDetail } from '../../../components/situation/types'
import { Disclosure, Notice, PageHeader, Segmented, StayModal, Status, type Segment } from '../../../components/ui'

type Props = {
  over: string
  focused: boolean
  entities: Segment[]
  reliability: { pending: boolean; text: string }
  horizon: string
  healths: Health[]
  signals: Signal[]
  glossary: { word: string; definition: string }[]
  guide: GuideProps
  detail?: VerdictDetail | null
}

export default function Show({ over, focused, entities, reliability, horizon, healths, signals, glossary, guide, detail }: Props) {
  const [asked, setAsked] = useState<AskedDetail | null>(null)
  const open = (health: Health) => (part: DetailPart) => setAsked({ structure: health.id, part })

  return (
    <StayModal>
      <Head title="Situation financière" />
      <PageHeader
        over={over}
        title="Situation financière"
        phrase="Comment va chaque structure, ce qui l’attend, et ce qu’il faut trancher ensemble."
        intro={
          signals.length > 0 && (
            <a className="ui-card-link" href="#a-trancher">
              {signalsSummary(signals)}
            </a>
          )
        }
        actions={<Segmented label="Structure" items={entities} />}
      />
      <PageGuide guide={guide} />
      <Notice tone={reliability.pending ? 'todo' : 'info'}>{reliability.text}</Notice>

      <div className={`ui-adm${focused ? ' is-focused' : ''}`} style={{ '--adm-cols': healths.length } as CSSProperties}>
        <Horizon id="adm-today" title="Aujourd’hui" text="Comment va chaque structure ?">
          {healths.map((health) => (
            <TodayCard key={health.id} health={health} onDetail={open(health)} />
          ))}
        </Horizon>
        <Horizon
          id="adm-soon"
          title="Les trois prochains mois"
          text={`Jusqu’au ${horizon} : ce qui va rentrer, sortir, et ce que la loi demande.`}
        >
          {healths.map((health) => (
            <SoonCard key={health.id} health={health} onDetail={open(health)} />
          ))}
        </Horizon>
        <Horizon id="adm-later" title="Plus loin" text="L’année, le budget, les prêts et ce que vaut chaque structure.">
          {healths.map((health) => (
            <LaterCard key={health.id} health={health} />
          ))}
        </Horizon>
      </div>

      <section className="ui-adm-sec" id="a-trancher" aria-labelledby="adm-signals">
        <div className="ui-adm-sec-h">
          <h2 className="ui-h2" id="adm-signals">
            Ce qu’on doit trancher ensemble
          </h2>
          <p>Ce que Claudy repère dans les chiffres, le plus urgent d’abord.</p>
        </div>
        {signals.length > 0 ? (
          <ol className="ui-card ui-adm-sig">
            {signals.map((signal, index) => (
              <li key={index}>
                <div>
                  <p>
                    {signal.entity && <b className="ui-adm-sig-e">{signal.entity}</b>}
                    {signal.text}
                  </p>
                  <Status {...signal.status} />
                </div>
                {signal.url && (
                  <a href={signal.url} className="ui-card-link">
                    Voir
                  </a>
                )}
              </li>
            ))}
          </ol>
        ) : (
          <p className="ui-card ui-card-b ui-adm-empty">Rien de particulier : les chiffres ne signalent aucun point à trancher.</p>
        )}
      </section>

      <Disclosure summary="Les mots de cette page">
        <dl className="ui-adm-glossary">
          {glossary.map(({ word, definition }) => (
            <div key={word}>
              <dt>{word}</dt>
              <dd>{definition}</dd>
            </div>
          ))}
        </dl>
      </Disclosure>

      <DetailDialog asked={asked} detail={detail} onClose={() => setAsked(null)} />
    </StayModal>
  )
}

function Horizon({ id, title, text, children }: { id: string; title: string; text: string; children: ReactNode }) {
  return (
    <section className="ui-adm-sec" aria-labelledby={id}>
      <div className="ui-adm-sec-h">
        <h2 className="ui-h2" id={id}>
          {title}
        </h2>
        <p>{text}</p>
      </div>
      <div className="ui-adm-cols">{children}</div>
    </section>
  )
}

function signalsSummary(signals: Signal[]) {
  const urgent = signals.filter((signal) => signal.level === 'no').length
  if (urgent > 0) return urgent === 1 ? '1 point à traiter' : `${urgent} points à traiter`
  return signals.length === 1 ? '1 point à connaître' : `${signals.length} points à connaître`
}
