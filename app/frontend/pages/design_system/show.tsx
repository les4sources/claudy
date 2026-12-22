// Le catalogue du design system de la nouvelle interface (Michael,
// 2026-12-21) : chaque bloc de `components/ui`, ses variantes et ses états.
// Rendu par `DesignSystemController#show`. Michael le passe en revue avant
// qu'on porte les écrans existants. Rien n'y est enregistré.
import { Head, Link } from '@inertiajs/react'

import { CATALOG, GROUPS, findEntry } from '../../components/design_system/catalog'
import { Prose } from '../../components/design_system/Specimen'
import type { DsProps } from '../../components/design_system/types'
import { Empty, PageHeader } from '../../components/ui'
import { useCurrentInView } from '../../components/ui/useCurrentInView'

export default function DesignSystem(props: DsProps) {
  const entry = findEntry(props.slug)
  const nav = useCurrentInView(props.slug)
  return (
    <>
      <Head title={entry ? `${entry.title} · Design System` : 'Design System'} />
      <div className="ds">
        <nav className="ds-nav" aria-label="Blocs du design system" ref={nav}>
          <Link className="ds-nav-home" href="/design-system" aria-current={entry ? undefined : 'page'}>
            Vue d’ensemble
          </Link>
          {GROUPS.map((group) => (
            <div className="ds-nav-g" key={group}>
              <p className="ds-nav-t">{group}</p>
              <ul>
                {CATALOG.filter((item) => item.group === group).map((item) => (
                  <li key={item.slug}>
                    <Link href={`/design-system/${item.slug}`} aria-current={item.slug === entry?.slug ? 'page' : undefined}>
                      {item.title}
                    </Link>
                  </li>
                ))}
              </ul>
            </div>
          ))}
        </nav>
        <div className="ds-main">{entry ? <EntryPage props={props} /> : props.slug ? <Unknown /> : <Overview />}</div>
      </div>
    </>
  )
}

function EntryPage({ props }: { props: DsProps }) {
  const entry = findEntry(props.slug)
  if (!entry) return null
  const index = CATALOG.indexOf(entry)
  const previous = CATALOG[index - 1]
  const next = CATALOG[index + 1]
  const { Demo } = entry
  return (
    <>
      <PageHeader crumbs={[{ label: 'Design System', href: '/design-system' }, { label: entry.group }, { label: entry.title }]} title={entry.title} phrase={<Prose text={entry.summary} />} />
      <div className="ds-meta">
        {entry.components.length > 0 && (
          <p>
            <span className="ds-meta-l">Composants</span>
            <span className="ds-meta-c">
              {entry.components.map((name) => (
                <code key={name}>{name}</code>
              ))}
            </span>
          </p>
        )}
        {entry.replaces && (
          <p>
            <span className="ds-meta-l">Remplace</span>
            <span>
              <Prose text={entry.replaces} />
            </span>
          </p>
        )}
      </div>
      <div className="ds-body-w">
        <Demo props={props} />
      </div>
      <nav className="ds-pn" aria-label="Bloc précédent et suivant">
        {previous ? (
          <Link href={`/design-system/${previous.slug}`} className="ds-pn-i">
            <span className="ui-muted">Précédent</span>
            {previous.title}
          </Link>
        ) : (
          <span />
        )}
        {next && (
          <Link href={`/design-system/${next.slug}`} className="ds-pn-i is-next">
            <span className="ui-muted">Suivant</span>
            {next.title}
          </Link>
        )}
      </nav>
    </>
  )
}

function Overview() {
  return (
    <>
      <PageHeader
        over="Nouvelle interface"
        title="Design System"
        phrase={`Les ${CATALOG.length} blocs avec lesquels chaque écran sera refait en React.`}
      />
      <div className="ds-principles">
        {[
          ['Une action principale', 'Un seul bouton teal par écran : ce qu’on vient y faire.'],
          ['Un état = une forme + un mot', 'La couleur confirme, elle ne dit jamais seule.'],
          ['Tout dans l’adresse', 'Filtres, onglets, tri, page : on partage, Précédent y revient.'],
          ['Lisible par tous', 'Contraste AA, cibles de 44 px, clavier partout, tutoiement.'],
        ].map(([title, text]) => (
          <div className="ds-principle" key={title}>
            <p className="ds-principle-t">{title}</p>
            <p>{text}</p>
          </div>
        ))}
      </div>
      {GROUPS.map((group) => (
        <section className="ds-ov-g" key={group} aria-label={group}>
          <h2 className="ui-h2">{group}</h2>
          <div className="ds-ov">
            {CATALOG.filter((item) => item.group === group).map((item) => (
              <Link key={item.slug} href={`/design-system/${item.slug}`} className="ds-ov-i">
                <span className="ds-ov-t">{item.title}</span>
                <span className="ds-ov-s">
                  <Prose text={item.summary} />
                </span>
                {item.replaces && (
                  <span className="ds-ov-r">
                    <Prose text={`Remplace ${item.replaces}`} />
                  </span>
                )}
              </Link>
            ))}
          </div>
        </section>
      ))}
    </>
  )
}

function Unknown() {
  return (
    <Empty title="Ce bloc n’existe pas" action={<Link className="ui-btn" href="/design-system">Voir tous les blocs</Link>}>
      Il a peut-être changé de nom.
    </Empty>
  )
}
