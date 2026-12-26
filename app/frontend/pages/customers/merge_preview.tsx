// Fusionner deux fiches du même client, second temps : vérifier puis confirmer.
// Rendu par `CustomersController#merge_preview` (`Customers::PageProps`).
import { Head } from '@inertiajs/react'

import { ActionButton, Button, Card, Facts, FormActions, Notice, PageHeader } from '../../components/ui'
import type { Customer } from './index'

type Side = Customer & { staysCount: number }

export type Props = { source: Side; target: Side; urls: { index: string; show: string; back: string; commit: string } }

const count = (stays: number) => (stays === 0 ? 'Aucun' : String(stays))

export default function MergePreview({ source, target, urls }: Props) {
  return (
    <>
      <Head title="Confirmer la fusion" />
      <PageHeader
        crumbs={[{ label: 'Clients', href: urls.index }, { label: source.name, href: urls.show }, { label: 'Fusionner', href: urls.back }, { label: 'Confirmer' }]}
        title="Confirmer la fusion"
        phrase={`${source.name} rejoint ${target.name}.`}
      />
      <div className="ui-stack">
        <div className="ui-form-row">
          <Card title="La fiche archivée">
            <Facts items={[{ label: 'Client', value: source.name }, { label: 'Email', value: source.email }, { label: 'Séjours à transférer', value: count(source.staysCount) }]} />
          </Card>
          <Card title="La fiche gardée">
            <Facts items={[{ label: 'Client', value: target.name }, { label: 'Email', value: target.email }, { label: 'Séjours déjà là', value: count(target.staysCount) }]} />
          </Card>
        </div>
        <Notice>Les séjours et les emails envoyés passent sur la fiche gardée, qui récupère aussi le téléphone, l’adresse et la TVA qui lui manquent.</Notice>
        <FormActions>
          <ActionButton variant="primary" icon="check" href={urls.commit} method="post">
            Fusionner
          </ActionButton>
          <Button href={urls.back}>Choisir une autre fiche</Button>
        </FormActions>
      </div>
    </>
  )
}
