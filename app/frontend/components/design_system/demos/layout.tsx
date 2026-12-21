import { useState } from 'react'

import { Button, Card, Code, Disclosure, Facts, PageHeader, Row, Rows, Segmented, Stat, Stats, Status, Tabs } from '../../ui'
import { Rules, Specimen } from '../Specimen'
import type { DsProps } from '../types'

export function Header() {
  return (
    <>
      <Specimen
        title="Complet"
        note="Fil d’Ariane, surtitre, titre, « Voir la procédure » (la page du Guide rattachée à l’écran), la phrase qui dit l’essentiel, puis les actions : une seule teal."
        code={'<PageHeader crumbs={…} over="Accueil" title="Séjour #1428" procedure={{ href }} phrase={…} actions={…} />'}
        plain
      >
        <PageHeader
          crumbs={[{ label: 'Séjours', href: '#' }, { label: 'Janvier 2027', href: '#' }, { label: 'Séjour #1428' }]}
          over="Accueil"
          title="Famille Dupont"
          procedure={{ href: '#', title: 'Préparer une arrivée' }}
          phrase={
            <>
              Arrivée <span className="ui-hl">vendredi à 17h</span>, 2 nuits au gîte.
            </>
          }
          actions={
            <>
              <Button variant="primary" icon="check">
                Confirmer
              </Button>
              <Button icon="pencil">Modifier</Button>
            </>
          }
        />
      </Specimen>
      <Specimen title="Minimal" note="Un titre et, si elle aide, une phrase. C’est la forme de la plupart des listes." code={'<PageHeader title="Clients" phrase="…" />'} plain>
        <PageHeader title="Clients" phrase="312 clients, dont 4 nouveaux ce mois-ci." />
      </Specimen>
      <Specimen title="Avec des pastilles de vue" note="Le choix de vue (Segmented) se met dans les actions, à droite du titre." plain>
        <PageHeader
          over="Cuisine"
          title="Prestations"
          actions={
            <Segmented
              label="Vue"
              items={[
                { label: 'Cuisine', href: '#cuisine', current: true, count: 4 },
                { label: 'Accueil', href: '#accueil', count: 2 },
              ]}
            />
          }
        />
      </Specimen>
      <Rules
        dos={['Le titre nomme la chose (le séjour, le client), pas l’action.', 'Sur téléphone, le titre reste sur la page, en plus petit : la barre du haut dit la section.']}
        donts={['Deux boutons teal dans les actions.', 'Un fil d’Ariane sur un écran de premier niveau.']}
      />
    </>
  )
}

export function Cards() {
  return (
    <>
      <Specimen title="Carte" note="Un bloc de la page, titré. Un compteur jaune dit ce qui attend." code={'<Card title="À valider" badge={3}>…</Card>'} plain>
        <div className="ds-grid-2">
          <Card title="À valider" badge={3}>
            <Rows>
              <Row icon="receipt" title="Facture Brico Dinant" sub={[<><Code>612000</Code> 84,20 €</>]} status={<Status kind="todo" label="À valider" />} />
              <Row icon="receipt" title="Facture Colruyt" sub={[<><Code>601100</Code> 132,75 €</>]} status={<Status kind="todo" label="À valider" />} />
              <Row icon="receipt" title="Facture VOO" sub={[<><Code>615000</Code> 49,99 €</>]} status={<Status kind="todo" label="À valider" />} />
            </Rows>
          </Card>
          <Card title="Arrivées du jour">
            <Rows>
              <Row icon="bed" title="Famille Dupont" href="#" sub={['Gîte · 2 nuits', 'Arrivée vers 17h']} status={<Status kind="ok" label="Confirmé" />} />
              <Row icon="tent" title="Scouts de Ciney" href="#" sub={['Camping · 4 nuits']} status={<Status kind="pre" label="Pré-confirmé" />} />
            </Rows>
            <a className="ui-card-link ui-card-foot" href="#">
              Voir l’agenda
            </a>
          </Card>
        </div>
      </Specimen>
      <Rules dos={['Une carte = une question (« qu’est-ce qui arrive aujourd’hui ? »).', 'Le lien de pied mène à la liste complète.']} donts={['Une carte dans une carte.']} />
    </>
  )
}

export function TabsDemo() {
  const [current, setCurrent] = useState('#general')
  const tabs = [
    { label: 'Général', href: '#general' },
    { label: 'Horaires', href: '#horaires' },
    { label: 'Emails', href: '#emails', count: 3 },
    { label: 'Accès', href: '#acces' },
  ]
  return (
    <>
      <Specimen
        title="Onglets de page"
        note="Les grandes parties d’un écran (Réglages de la Cuisine, onglets d’une fiche). Chaque onglet est une adresse."
        code={'<Tabs label="Réglages" items={[{ label, href, current, count }]} />'}
        plain
      >
        <div
          onClickCapture={(event) => {
            const link = (event.target as HTMLElement).closest('a')
            if (link) {
              event.preventDefault()
              event.stopPropagation()
              setCurrent(link.getAttribute('href') ?? '#general')
            }
          }}
        >
          <Tabs label="Réglages" items={tabs.map((tab) => ({ ...tab, current: tab.href === current }))} aside={<Button small>Enregistrer</Button>} />
          <p className="ds-body">Contenu de l’onglet « {tabs.find((tab) => tab.href === current)?.label} ».</p>
        </div>
      </Specimen>
      <Specimen title="Pastilles de vue (Segmented)" note="Pour choisir une VUE ou un filtre dans une même liste : En cours | Terminés, une structure, une période." code={'<Segmented label="Vue" items={[…]} />'}>
        <Segmented
          label="Vue"
          items={[
            { label: 'En cours', href: '#en-cours', current: true, count: 12 },
            { label: 'Terminés', href: '#termines', count: 48 },
          ]}
        />
      </Specimen>
      <Specimen title="Beaucoup de pastilles" note="Sur téléphone, la rangée défile de côté, le choix en cours en vue.">
        <Segmented
          label="Structure"
          items={[
            { label: 'Toutes', href: '#toutes' },
            { label: 'Fondation', href: '#fondation' },
            { label: 'Association', href: '#association', current: true },
            { label: 'Domaine', href: '#domaine' },
            { label: 'Boulangerie', href: '#boulangerie' },
          ]}
        />
      </Specimen>
      <Rules dos={['Onglets = parties d’un écran ; pastilles = vues d’une même liste.', 'Le compteur ne montre que ce qui attend.']} donts={['Plus de 6 onglets : c’est une barre de navigation, pas des onglets.']} />
    </>
  )
}

export function FactsDemo() {
  return (
    <>
      <Specimen title="Fiche" note="Libellé → valeur. Une valeur absente se dit, elle ne laisse pas un trou." code={'<Facts items={[{ label: "Client", value: … }]} />'}>
        <Facts
          items={[
            { label: 'Client', value: <a href="#">Famille Dupont</a> },
            { label: 'Dates', value: 'du ven. 8 au dim. 10 janvier 2027 (2 nuits)' },
            { label: 'Composition', value: 'Gîte de la Glycine · 8 personnes' },
            { label: 'Statut', value: <Status kind="ok" label="Confirmé" /> },
            { label: 'Téléphone', value: '' },
            { label: 'Note interne', value: 'Arrivée tardive, clé dans la boîte.' },
          ]}
        />
      </Specimen>
      <Rules dos={['Libellés courts, sans deux-points.', 'Les liens mènent à la fiche de la chose (le client, le compte).']} />
    </>
  )
}

export function StatsDemo() {
  return (
    <>
      <Specimen
        title="Chiffres clés"
        note="Une tuile = un chiffre, son libellé, une précision. La flèche dit le sens ; le ton dit si c’est une bonne nouvelle."
        code={'<Stats><Stat label="Nuitées" value="184" trend={{ direction: "up", text: "+12 %", good: true }} /></Stats>'}
        plain
      >
        <Stats label="Janvier 2027">
          <Stat icon="bed" label="Nuitées" value="184" trend={{ direction: 'up', text: '+12 % sur un an', good: true }} sub="janvier 2027" />
          <Stat icon="calendar" label="Séjours" value="23" trend={{ direction: 'flat', text: 'comme l’an dernier' }} />
          <Stat icon="receipt" label="Factures en retard" value="5" trend={{ direction: 'up', text: '+2 cette semaine', good: false }} href="#" />
          <Stat icon="wallet" label="En banque" value="12 450 €" sub="Fondation, au 21 décembre" />
        </Stats>
      </Specimen>
      <Rules dos={['4 tuiles au plus sur une ligne.', 'Une tuile cliquable mène au détail du chiffre.']} donts={['Un chiffre sans libellé ni période.']} />
    </>
  )
}

export function DisclosureDemo(_: { props: DsProps }) {
  return (
    <>
      <Specimen title="Repli" note="Ce qui sert rarement reste fermé : l’historique, les détails techniques, les lignes passées." code={'<Disclosure summary="Voir les lignes passées" count={12}>…</Disclosure>'}>
        <Disclosure summary="Voir les lignes passées" count={3}>
          <Rows>
            <Row icon="receipt" title="Acompte reçu" sub={['2 décembre · virement']} aside={<span className="ui-row-amt">240,00 €</span>} />
            <Row icon="receipt" title="Facture envoyée" sub={['28 novembre']} />
            <Row icon="mail" title="Confirmation envoyée" sub={['27 novembre']} />
          </Rows>
        </Disclosure>
        <Disclosure summary="Détails techniques" open>
          <p className="ds-body">Ouvert par défaut avec <code>open</code>.</p>
        </Disclosure>
      </Specimen>
    </>
  )
}
