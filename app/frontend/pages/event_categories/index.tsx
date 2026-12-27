// Les types d'événements. Rendu par `EventCategoriesController#index`
// (`Settings::EventCategoryProps`).
import { RecordList } from '../../components/settings/RecordList'
import { Code, Dot } from '../../components/ui'

export type Props = {
  categories: { id: number; name: string; url: string; color: string; pole: string | null; slug: string }[]
  urls: { events: string; new: string }
}

export default function Index({ categories, urls }: Props) {
  return (
    <RecordList
      crumbs={[{ label: 'Événements', href: urls.events }, { label: 'Types' }]}
      title="Types d’événements"
      phrase="Leur couleur dans Claudy, et leur pôle sur le site."
      newLabel="Nouveau type"
      newUrl={urls.new}
      rows={categories}
      empty="Pas encore de type."
      columns={[
        {
          key: 'name',
          label: 'Nom',
          render: (category) => (
            <span className="ui-nowrap">
              <Dot color={category.color} />
              <a href={category.url}>{category.name}</a>
            </span>
          ),
        },
        { key: 'pole', label: 'Pôle sur le site', render: ({ pole }) => pole ?? '—' },
        { key: 'slug', label: 'Identifiant', render: ({ slug }) => <Code>{slug}</Code> },
      ]}
    />
  )
}
