// Reporting › Site web : les visites de www.les4sources.be, mesurées sans
// cookie. Données : `SiteStats::PageProps`.
import { Head } from '@inertiajs/react'
import type { ReactNode } from 'react'

import { DailyTraffic, type TrafficDay } from '../../components/reports/DailyTraffic'
import { formatNumber } from '../../components/reports/scale'
import { Card, Disclosure, Empty, PageHeader, Segmented, Stat, Stats, Table, type Column, type Segment, type Trend } from '../../components/ui'

type Figure = { value: number; change: number | null }
type ContentPage = { label: string; path: string; url: string | null; siteUrl: string; visits: number; pageviews: number; clicks: number; submissions: number }
type Rank = { label?: string; campaign?: string; source?: string; medium?: string; visits?: number; pageviews?: number; count?: number; share?: number | null }
type RankingKey =
  | 'topPages' | 'entryPages' | 'sources' | 'campaigns' | 'funnel' | 'requestsBySource' | 'events'
  | 'reservationPages' | 'devices' | 'countries' | 'browsers' | 'operatingSystems' | 'tallyForms' | 'notFoundPages'

export type Props = {
  periods: Segment[]
  periodLabel: string
  from: string
  to: string
  figures: Record<'visits' | 'pageviews' | 'pagesPerVisit' | 'bounceRate' | 'requests', Figure>
  currentVisitors: number
  days: TrafficDay[]
  eventPages: ContentPage[]
  experiencePages: ContentPage[]
  rankings: Record<RankingKey, Rank[]>
}

type RankColumn = [key: keyof Rank, label: string]
const VISITS: RankColumn = ['visits', 'Visites']
const SHARE: RankColumn = ['share', 'Part']

// Chaque classement : son titre, ses colonnes, ce qu'il dit quand il est vide.
const RANKINGS: { key: RankingKey; title: string; columns: RankColumn[]; sub?: string; empty?: string }[] = [
  { key: 'topPages', title: 'Pages les plus vues', columns: [['label', 'Page'], VISITS, ['pageviews', 'Vues']] },
  { key: 'entryPages', title: 'Pages d’arrivée', sub: 'La première page vue de chaque visite.', columns: [['label', 'Page'], VISITS] },
  { key: 'sources', title: 'Sources', sub: 'D’où arrivent les visiteurs : moteur de recherche, réseau social, lien, accès direct.', columns: [['label', 'Source'], VISITS] },
  {
    key: 'campaigns',
    title: 'Campagnes',
    sub: 'Liens marqués utm_campaign ou utm_source (newsletter, publication…).',
    empty: 'Aucune visite arrivée par un lien de campagne.',
    columns: [['campaign', 'Campagne'], ['source', 'Source'], ['medium', 'Support'], VISITS],
  },
  { key: 'funnel', title: 'Entonnoir de réservation', sub: 'Visiteurs distincts à chaque étape, en part des visites du site.', columns: [['label', 'Étape'], ['count', 'Visiteurs'], SHARE] },
  {
    key: 'requestsBySource',
    title: 'Demandes par source',
    sub: 'La source de la visite du site qui a précédé la demande, le même jour.',
    empty: 'Aucune demande de réservation sur cette période.',
    columns: [['label', 'Source'], ['count', 'Demandes']],
  },
  { key: 'events', title: 'Clics clés', columns: [['label', 'Action'], ['visits', 'Visiteurs'], ['count', 'Clics']] },
  { key: 'reservationPages', title: 'D’où part le clic « Réserver »', empty: 'Aucun clic « Réserver » sur cette période.', columns: [['label', 'Page'], ['count', 'Clics']] },
  { key: 'devices', title: 'Appareils', columns: [['label', 'Appareil'], VISITS, SHARE] },
  { key: 'countries', title: 'Pays', columns: [['label', 'Pays'], VISITS, SHARE] },
  { key: 'browsers', title: 'Navigateurs', columns: [['label', 'Navigateur'], VISITS, SHARE] },
  { key: 'operatingSystems', title: 'Systèmes', columns: [['label', 'Système'], VISITS, SHARE] },
  { key: 'tallyForms', title: 'Formulaires Tally envoyés', empty: 'Aucun formulaire Tally envoyé depuis le site sur cette période.', columns: [['label', 'Formulaire'], ['count', 'Envois']] },
  {
    key: 'notFoundPages',
    title: 'Pages introuvables (404)',
    sub: 'Adresses demandées qui n’existent pas : liens cassés à corriger ou à rediriger.',
    empty: 'Aucune page introuvable visitée sur cette période.',
    columns: [['label', 'Adresse'], ['count', 'Vues']],
  },
]

export default function Show({ periods, periodLabel, from, to, figures, currentVisitors, days, eventPages, experiencePages, rankings }: Props) {
  return (
    <>
      <Head title="Statistiques du site web" />
      <PageHeader
        over="Reporting"
        title="Statistiques du site web"
        phrase={`www.les4sources.be, du ${from} au ${to}.`}
        intro={`Comparé aux ${periodLabel} précédents. Mesuré sans cookie : une visite, c’est un visiteur sur une journée.`}
        actions={<Segmented label="Période" items={periods} />}
      />
      <div className="ui-stack">
        <Stats label="Chiffres de la période">
          <Stat label="Visites" value={formatNumber(figures.visits.value)} trend={trend(figures.visits)} />
          <Stat label="Pages vues" value={formatNumber(figures.pageviews.value)} trend={trend(figures.pageviews)} />
          <Stat label="Pages par visite" value={formatNumber(figures.pagesPerVisit.value)} trend={trend(figures.pagesPerVisit)} />
          <Stat label="Rebond" value={`${formatNumber(figures.bounceRate.value)} %`} trend={trend(figures.bounceRate, true)} sub="visites d’une seule page" />
          <Stat label="Demandes de réservation" value={formatNumber(figures.requests.value)} trend={trend(figures.requests)} sub="envoyées par le formulaire" />
          <Stat label="En ce moment" value={formatNumber(currentVisitors)} sub="visiteurs, 30 dernières minutes" />
        </Stats>

        <Card title="Jour par jour">
          <DailyTraffic days={days} />
        </Card>

        <div className="rp-pair">
          <ContentCard title="Événements" rows={eventPages} empty="Aucune fiche événement visitée sur cette période." />
          <ContentCard title="Activités" rows={experiencePages} empty="Aucune fiche activité visitée sur cette période." />
          {RANKINGS.map(({ key, title, sub, columns, empty = 'Rien sur cette période.' }) => (
            <Card key={key} title={title} sub={sub}>
              <Table caption={title} rows={rankings[key]} rowKey={(row) => `${row.label ?? row.campaign}-${row.source ?? ''}-${row.medium ?? ''}`} empty={<Empty>{empty}</Empty>} columns={columns.map(rankColumn)} />
            </Card>
          ))}
        </div>

        <Disclosure summary="Comment c’est mesuré">
          <div className="ui-body space-y-2">
            <p>Le site ne dépose aucun cookie et n’écrit rien dans le navigateur du visiteur. À chaque page, il envoie à Claudy l’adresse de la page et le site d’où vient le visiteur.</p>
            <p>
              Claudy en tire une empreinte du jour : un calcul à partir de l’adresse IP, du navigateur et d’une clé secrète renouvelée chaque jour. L’adresse IP n’est jamais enregistrée, et la clé d’une journée
              est détruite dès le lendemain, à la première visite ou à l’ouverture de cette page : impossible ensuite de reconnaître quelqu’un d’un jour à l’autre. Un visiteur qui revient trois jours compte donc
              trois visites.
            </p>
            <p>Les robots et les membres connectés à Claudy ne sont pas comptés. Le pays vient de Cloudflare. Un visiteur dont le navigateur bloque les scripts n’est pas compté.</p>
          </div>
        </Disclosure>
      </div>
    </>
  )
}

// L'évolution face à la période précédente ; `inverse` : une hausse est une
// mauvaise nouvelle (le rebond).
function trend({ change }: Figure, inverse = false): Trend | undefined {
  if (change === null) return undefined
  if (change === 0) return { direction: 'flat', text: 'stable' }
  return { direction: change > 0 ? 'up' : 'down', text: `${change > 0 ? '+' : '−'}${formatNumber(Math.abs(change))} %`, good: change > 0 !== inverse }
}

function rankColumn([key, label]: RankColumn): Column<Rank> {
  const text = key === 'label' || key === 'campaign' || key === 'source' || key === 'medium'
  return { key, label, align: text ? 'left' : 'right', render: (row) => rankValue(key, row[key], text) }
}

function rankValue(key: keyof Rank, value: Rank[keyof Rank], text: boolean): ReactNode {
  if (text) return <span className="break-words">{value}</span>
  if (value === null || value === undefined) return '—'
  return key === 'share' ? `${formatNumber(Number(value))} %` : formatNumber(Number(value))
}

function ContentCard({ title, rows, empty }: { title: string; rows: ContentPage[]; empty: string }) {
  return (
    <Card title={title} sub="Les visites de chaque fiche, et ce qu’elles déclenchent : clics d’inscription ou de contact, formulaires Tally envoyés.">
      <Table
        caption={`Fiches vues : ${title.toLowerCase()}`}
        rows={rows}
        rowKey={(row) => row.path}
        empty={<Empty>{empty}</Empty>}
        columns={[
          {
            key: 'label',
            label: 'Fiche',
            render: (row) => (
              <>
                {row.url ? <a href={row.url}>{row.label}</a> : row.label}
                <a className="block ui-small ui-muted break-all" href={row.siteUrl} target="_blank" rel="noopener">
                  {row.path}
                </a>
              </>
            ),
          },
          { key: 'visits', label: 'Visites', align: 'right', render: (row) => formatNumber(row.visits), mobile: 'aside' },
          { key: 'views', label: 'Vues', align: 'right', render: (row) => formatNumber(row.pageviews) },
          { key: 'clicks', label: 'Clics', align: 'right', render: (row) => formatNumber(row.clicks) },
          { key: 'submissions', label: 'Formulaires', align: 'right', render: (row) => formatNumber(row.submissions) },
        ]}
      />
    </Card>
  )
}
