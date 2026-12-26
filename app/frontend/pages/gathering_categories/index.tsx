// Les types de rassemblements : leur nature, leurs horaires habituels et ce que
// propose leur page. Rendu par `GatheringCategoriesController#index`
// (`GatheringCategories::PageProps`).
import { Head } from '@inertiajs/react'

import { Badge, Button, Dot, Empty, PageHeader, Table } from '../../components/ui'

export type Props = {
  categories: { id: number; name: string; color: string; url: string; kind: string; startsAt: string | null; duration: string | null; options: string[] }[]
  urls: { gatherings: string; new: string }
}

const VARIES = <span className="ui-muted">Variable</span>

export default function Index({ categories, urls }: Props) {
  return (
    <>
      <Head title="Types de rassemblements" />
      <PageHeader
        crumbs={[{ label: 'Rassemblements', href: urls.gatherings }, { label: 'Types' }]}
        title="Types de rassemblements"
        phrase="Leur couleur dans l’agenda, leurs horaires habituels, et ce que propose leur page."
        actions={
          <Button variant="primary" icon="plus" href={urls.new}>
            Nouveau type
          </Button>
        }
      />
      <section className="ui-card ui-list-card" aria-label="Les types">
        <Table
          caption="Les types de rassemblements"
          rows={categories}
          rowKey={(category) => category.id}
          empty={<Empty>Pas encore de type.</Empty>}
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
            { key: 'kind', label: 'Nature', mobile: 'bare', render: (category) => category.kind },
            { key: 'startsAt', label: 'Début', render: (category) => category.startsAt ?? VARIES },
            { key: 'duration', label: 'Durée', render: (category) => category.duration ?? VARIES },
            {
              key: 'options',
              label: 'Sur sa page',
              mobile: 'bare',
              render: (category) => (
                <span className="ui-badges">
                  {category.options.map((option) => (
                    <Badge key={option}>{option}</Badge>
                  ))}
                </span>
              ),
            },
          ]}
        />
      </section>
    </>
  )
}
