import { useLayoutEffect, useState, type ReactNode } from 'react'

import { Bay } from './Bay'
import { Icon } from './Icon'
import { useWentOut } from './useWentOut'

export type Crumb = { label: string; href?: string }

// En-tête d'écran de la nouvelle interface (`header.ui-phead` des vues v2) :
// fil d'Ariane, surtitre, titre, lien « Voir la procédure » (la page du Guide
// rattachée à l'écran), une phrase qui dit l'essentiel, puis les actions.
// Remplace `layouts/components/page_header` (249 écrans Slim).
//
// La fenêtre du logo est à gauche du titre. `waiting` : ce qui attend une
// réponse sur cet écran, une vitre allumée par chose, nommée sous la phrase ;
// `[]` dit « Rien n’attend de réponse ». Sans `waiting`, l'écran n'en sait rien :
// fenêtre éteinte, sans texte. Pas de `.ui-hl` dans la phrase : le jaune plein
// veut dire « ça attend ».
//
// `dense` : l'en-tête des écrans d'outil (la Comptabilité › Livres, Michael
// 2026-12-22 : « hyper fonctionnel, pas de grand logo ») : sans fenêtre, titre
// plus petit, étiquettes sur la ligne du titre, phrase en texte courant sur
// une ligne, actions centrées à droite. Ni surtitre ni `waiting` : la barre
// de section dit déjà où l'on est, et un outil de comptable n'attend personne.
//
// Sur téléphone, la barre du haut dit la SECTION (« Séjours ») ; le titre
// reste donc sur la page, en plus petit, avec « Voir la procédure ». Il ne
// s'efface (à l'œil seulement) que s'il répète mot pour mot la barre.
export function PageHeader({
  over,
  title,
  phrase,
  actions,
  crumbs,
  procedure,
  waiting,
  tags,
  intro,
  dense = false,
}: {
  over?: ReactNode
  title: string
  phrase?: ReactNode
  actions?: ReactNode
  crumbs?: Crumb[]
  procedure?: { href: string; title?: string }
  waiting?: string[]
  // Étiquettes et statut de la fiche, au-dessus du titre.
  tags?: ReactNode
  // Texte courant sous la phrase, quand il est trop long pour elle.
  intro?: ReactNode
  dense?: boolean
}) {
  const wentOut = useWentOut(waiting?.length, title)
  const [repeated, setRepeated] = useState(false)
  useLayoutEffect(() => {
    setRepeated(document.querySelector('.ui-mtop-t')?.textContent?.trim() === title.trim())
  }, [title])

  if (dense) {
    return (
      <header className="ui-phead ui-phead-dense">
        <div className="ui-phead-t">
          {crumbs && crumbs.length > 0 && <Crumbs crumbs={crumbs} />}
          <div className="ui-title-row">
            <h1 className={`ui-h1 ui-h1-keep${repeated ? ' is-repeated' : ''}`}>{title}</h1>
            {tags}
            {procedure && <Procedure procedure={procedure} />}
          </div>
          {phrase && <p className="ui-phead-p">{phrase}</p>}
          {intro && <div className="ui-phead-i">{intro}</div>}
        </div>
        {actions && <div className="ui-actions">{actions}</div>}
      </header>
    )
  }

  return (
    <header className="ui-phead ui-phead-bay">
      <Bay lit={waiting?.length} wentOut={wentOut} />
      <div className="ui-phead-c">
        <div className="ui-phead-t">
          {crumbs && crumbs.length > 0 && <Crumbs crumbs={crumbs} />}
          {tags && <div className="ui-phead-tags">{tags}</div>}
          {over && <p className="ui-over">{over}</p>}
          <div className="ui-title-row">
            <h1 className={`ui-h1 ui-h1-keep${repeated ? ' is-repeated' : ''}`}>{title}</h1>
            {procedure && <Procedure procedure={procedure} />}
          </div>
          {phrase && <p className="ui-phrase">{phrase}</p>}
          {intro && <div className="ui-phead-i">{intro}</div>}
          {waiting && (
            <p className="ui-phead-w">
              {waiting.length > 0 && (
                <>
                  <strong>Ça attend :</strong> {waiting.join(', ')}
                </>
              )}
              {waiting.length === 0 && wentOut === 0 && 'Rien n’attend de réponse.'}
              <span role="status">{wentOut > 0 && 'Plus rien n’attend : la fenêtre s’éteint.'}</span>
            </p>
          )}
        </div>
        {actions && <div className="ui-actions">{actions}</div>}
      </div>
    </header>
  )
}


function Crumbs({ crumbs }: { crumbs: Crumb[] }) {
  return (
    <nav aria-label="Fil d’Ariane">
      <ol className="ui-crumbs">
        {crumbs.map((crumb, index) => (
          <li key={`${crumb.label}-${index}`}>
            {crumb.href ? <a href={crumb.href}>{crumb.label}</a> : <span aria-current="page">{crumb.label}</span>}
          </li>
        ))}
      </ol>
    </nav>
  )
}

function Procedure({ procedure }: { procedure: { href: string; title?: string } }) {
  return (
    <a className="ui-procedure" href={procedure.href} title={procedure.title ? `Le Guide : ${procedure.title}` : undefined}>
      <Icon name="guide" size={15} />
      Voir la procédure
    </a>
  )
}
