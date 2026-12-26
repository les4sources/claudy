import { Code, Icon, PLATFORMS, PlatformIcon, type Platform } from '../../ui'
import { ICONS, type IconName } from '../../ui/glyphs'
import { Rules, Specimen } from '../Specimen'

// Contraste WCAG entre deux couleurs (#rrggbb).
export function contrast(a: string, b: string) {
  const lum = (hex: string) => {
    const [r, g, bl] = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255).map((c) => (c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4))
    return 0.2126 * r + 0.7152 * g + 0.0722 * bl
  }
  const [hi, lo] = [lum(a), lum(b)].sort((x, y) => y - x)
  return (hi + 0.05) / (lo + 0.05)
}

// `text` : une encre, montrée en texte sur le papier (son contraste est
// celui du texte sur le fond des pages). `edge` : un bord, montré en bord.
type Swatch = { token: string; hex: string; role: string; on?: string; text?: boolean; edge?: boolean }

const GROUPS: { title: string; note: string; swatches: Swatch[] }[] = [
  {
    title: 'Teal et papier',
    note: 'Le teal porte la marque, le texte et l’action principale. Le papier est le fond de toutes les pages ; le blanc, celui des cartes.',
    swatches: [
      { token: '--ui-teal', hex: '#224246', role: 'Texte, action principale, barre latérale', on: '#ffffff' },
      { token: '--ui-teal-soft', hex: '#2e585d', role: 'Survol de l’action principale', on: '#ffffff' },
      { token: '--ui-teal-deep', hex: '#182f32', role: 'Infobulles, message en bas d’écran', on: '#ffffff' },
      { token: '--ui-paper', hex: '#faf6f0', role: 'Fond des pages' },
      { token: '--ui-paper-2', hex: '#fbf9f5', role: 'Fond des pieds et des zones calmes' },
      { token: '--ui-surface', hex: '#f3f6f5', role: 'Survol, pastilles neutres' },
    ],
  },
  {
    title: 'Encres et lignes',
    note: 'Trois encres, toutes lisibles (AA) sur le papier, et le bord des contrôles (3 : 1 suffit). Les lignes séparent sans encadrer.',
    swatches: [
      { text: true, token: '--ui-ink', hex: '#224246', role: 'Texte principal' },
      { text: true, token: '--ui-ink2', hex: '#4b6265', role: 'Libellés, texte secondaire' },
      { text: true, token: '--ui-ink3', hex: '#5c6f72', role: 'Texte discret (dates, précisions)' },
      { edge: true, token: '--ui-control', hex: '#7a8d8f', role: 'Bord des champs et des boutons' },
      { token: '--ui-line', hex: '#e7dfd2', role: 'Bord des cartes' },
      { token: '--ui-line-soft', hex: '#efe9df', role: 'Séparateurs de lignes' },
    ],
  },
  {
    title: 'Signaux',
    note: 'Chaque ton a une teinte de fond et une encre lisible dessus. Le jaune souligne ce qui attend une action ; il ne sert jamais de texte.',
    swatches: [
      { token: '--ui-yellow', hex: '#eac20b', role: 'Soulignement, compteurs, onglet actif', on: '#224246' },
      { token: '--ui-yellow-tint', hex: '#fcf4cc', role: 'À faire (fond)', on: '#6f5b00' },
      { token: '--ui-green-tint', hex: '#dcf3ea', role: 'Fait, confirmé (fond)', on: '#00744b' },
      { token: '--ui-blue-tint', hex: '#e4ecff', role: 'En cours, information (fond)', on: '#3a63b8' },
      { token: '--ui-red-tint', hex: '#fbe6e2', role: 'Refusé, erreur (fond)', on: '#b83a2a' },
    ],
  },
  {
    title: 'Familles',
    note: 'De quoi on parle, dans des teintes tirées de la marque. Jamais un état : ces quatre teintes ne sont pas celles des signaux, et le pictogramme dit la même chose sans elles.',
    swatches: [
      { token: '--ui-stay-tint', hex: '#d6e4e2', role: 'Séjour : lits, tentes, salles, arrivées', on: '#224246' },
      { token: '--ui-table-tint', hex: '#ffdcb5', role: 'Table : repas, buffets, cuisine', on: '#8a4508' },
      { token: '--ui-activity-tint', hex: '#edf2cd', role: 'Activité : balades, ateliers', on: '#5a6716' },
      { token: '--ui-money-tint', hex: '#ece3d6', role: 'Argent : factures, frais, bons cadeaux', on: '#6b5437' },
    ],
  },
]

export function Colors() {
  return (
    <>
      {GROUPS.map((group) => (
        <Specimen key={group.title} title={group.title} note={group.note} plain>
          <div className="ds-swatches">
            {group.swatches.map((swatch) => {
              const ink = swatch.text ? swatch.hex : swatch.on ?? '#224246'
              const background = swatch.text || swatch.edge ? '#faf6f0' : swatch.hex
              const ratio = contrast(background, swatch.edge ? swatch.hex : ink)
              return (
                <div className="ds-swatch" key={swatch.token}>
                  <div className="ds-swatch-c" style={{ background, color: ink, ...(swatch.edge && { border: `3px solid ${swatch.hex}` }) }}>
                    Aa
                    <span className="ds-swatch-r">{`${ratio.toFixed(1).replace('.', ',')}\u00a0:\u00a01`}</span>
                  </div>
                  <code>{swatch.token}</code>
                  <span className="ds-swatch-h">{swatch.hex}</span>
                  <span className="ds-swatch-role">{swatch.role}</span>
                </div>
              )
            })}
          </div>
        </Specimen>
      ))}
      <Rules
        dos={[
          'Une seule action principale teal par écran.',
          'Un état = une forme + un mot ; la couleur ne fait que confirmer.',
          'Contraste AA partout : 4,5 : 1 pour le texte, 3 : 1 pour les bords des contrôles.',
        ]}
        donts={['Prendre une teinte de famille pour dire un état, ou l’inverse.', 'Écrire en jaune, en vert clair ou en gris plus pâle que --ui-ink3.', 'Reprendre l’indigo ou le bleu Tailwind de l’ancienne interface.']}
      />
    </>
  )
}

export function Typography() {
  return (
    <>
      <Specimen title="Averia parle, Be Vietnam Pro travaille" note="Averia Serif Libre pour ce qui s’adresse à la personne (titres, phrases, chiffres clés) ; Be Vietnam Pro pour tout le reste." plain>
        <div className="ds-type">
          <div className="ds-type-r">
            <span className="ds-type-l">Titre d’écran · .ui-h1 · --ui-t-display · 36, 28 sur téléphone</span>
            <p className="ui-h1">Les séjours de janvier</p>
          </div>
          <div className="ds-type-r">
            <span className="ds-type-l">Phrase d’en-tête, titre de fenêtre · .ui-phrase · --ui-t-phrase · 24, 21 sur téléphone</span>
            <p className="ui-phrase">
              <span className="ui-hl">3 arrivées</span> aujourd’hui, dont une à préparer.
            </p>
          </div>
          <div className="ds-type-r">
            <span className="ds-type-l">Titre de partie, de carte · .ui-h2 · --ui-t-head · 21, 20 sur téléphone</span>
            <p className="ui-h2">Ce qui attend une réponse</p>
          </div>
          <div className="ds-type-r">
            <span className="ds-type-l">Titre dans une carte · .ui-h3 · --ui-t-body · 15 gras</span>
            <p className="ui-h3">Arrivées du jour</p>
          </div>
          <div className="ds-type-r">
            <span className="ds-type-l">Surtitre, colonne, compteur · .ui-over · --ui-t-label · 12</span>
            <p className="ui-over">Comptabilité · Fondation</p>
          </div>
          <div className="ds-type-r">
            <span className="ds-type-l">Texte de travail · .ui-body · --ui-t-body · 15</span>
            <p className="ds-body">La fiche du séjour rassemble tout : la composition, les repas, les paiements et la discussion avec l’équipe.</p>
          </div>
          <div className="ds-type-r">
            <span className="ds-type-l">Précision, date, aide · .ui-small · --ui-t-small · 13</span>
            <p className="ui-muted ui-small">Modifié par Camille le 14 décembre à 9h12</p>
          </div>
          <div className="ds-type-r">
            <span className="ds-type-l">Texte à lire en paragraphes · --ui-t-read · 16</span>
            <p className="ui-phead-i">Le Guide et les introductions se lisent d’affilée : un peu plus grand, un peu plus d’air, jamais plus de 62 caractères par ligne.</p>
          </div>
          <div className="ds-type-r">
            <span className="ds-type-l">Chiffre clé · .ui-stat-v · --ui-t-large · 30, 26 sur téléphone</span>
            <p className="ui-stat-v">12 450 €</p>
          </div>
          <div className="ds-type-r">
            <span className="ds-type-l">Chiffres · tabulaires</span>
            <p className="ds-body ds-num">1 234,50 € · 98,00 € · 12 450,00 €</p>
          </div>
          <div className="ds-type-r">
            <span className="ds-type-l">Code · &lt;Code&gt; · compte, bon cadeau, référence</span>
            <p className="ds-body">
              Facture au compte <Code>612000</Code>, payée avec le bon <Code>4S-K7QM-2XHT</Code>.
            </p>
          </div>
        </div>
      </Specimen>
      <Rules
        dos={['Tutoyer, toujours.', 'Une phrase qui dit l’essentiel sous le titre, plutôt qu’un paragraphe d’aide.', 'Majuscule au premier mot seulement : « Notes de frais », pas « Notes De Frais ».', 'Le mois en entier : « 10 janvier 2027 », pas « 10 janv. ».', 'L’heure sans espaces : « 10h40 », « 17h ».']}
        donts={['Une taille en pixels dans un écran : prendre un des huit rôles.', 'Des capitales pour insister.', 'Plus de deux tailles de titre dans une même carte.']}
      />
    </>
  )
}

export function Pictograms() {
  const names = Object.keys(ICONS) as IconName[]
  return (
    <>
      <Specimen
        title={`Les ${names.length} pictogrammes`}
        note="Trait de 1,75 px, 24 × 24, copies exactes de ceux des vues Slim (InterfaceHelper::ICONS, vérifiées par un test). Un pictogramme accompagne un mot ; seul, il lui faut un nom (aria-label) et une infobulle."
        code={'<Icon name="calendar" size={18} />'}
        plain
      >
        <ul className="ds-icons">
          {names.map((name) => (
            <li key={name}>
              <Icon name={name} size={22} />
              <code>{name}</code>
            </li>
          ))}
        </ul>
      </Specimen>
      <Specimen
        title="Les plateformes"
        note="D’où vient une réservation (bande de l’agenda, fiche séjour). Le logo est décoratif : le nom se dit à côté ou dans l’intitulé."
        code={'<PlatformIcon platform="airbnb" />'}
        plain
      >
        <ul className="ds-icons">
          {(Object.keys(PLATFORMS) as Platform[]).map((platform) => (
            <li key={platform}>
              <PlatformIcon platform={platform} />
              <code>{platform}</code>
            </li>
          ))}
        </ul>
      </Specimen>
    </>
  )
}
