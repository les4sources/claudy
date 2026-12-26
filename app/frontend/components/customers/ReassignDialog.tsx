// Donner les séjours cochés à un autre client : un qui existe, ou un nouveau
// créé au passage (`CustomersController#reassign`).
import { router, useForm } from '@inertiajs/react'
import { useEffect, useId, type FormEvent } from 'react'

import { Button, ChoiceField, Dialog, SearchableSelect, Skeleton, TextField, type SelectOption } from '../ui'

export function ReassignDialog({
  url,
  stayIds,
  // Tous les autres clients : chargés à la première ouverture.
  targets,
  open,
  onClose,
  onDone,
}: {
  url: string
  stayIds: number[]
  targets?: SelectOption[]
  open: boolean
  onClose: () => void
  onDone: () => void
}) {
  const formId = useId()
  const form = useForm({ mode: 'existing', targetId: '', firstName: '', lastName: '', email: '', customerType: 'individual', organizationName: '' })
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>

  useEffect(() => {
    if (!open) return
    form.reset()
    form.clearErrors()
    if (!targets) router.reload({ only: ['targets'] })
  }, [open])

  const set = (field: keyof typeof data, value: string) => {
    form.setData((all) => ({ ...all, [field]: value }))
    form.clearErrors()
  }
  const bind = (field: keyof typeof data) => ({ value: data[field], error: errors[field], onChange: (event: { target: { value: string } }) => set(field, event.target.value) })

  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (data.mode === 'existing' && !data.targetId) return form.setError('targetId', 'Choisis le client.')
    if (data.mode === 'new') {
      if (data.customerType === 'organization' && !data.organizationName.trim()) return form.setError('organizationName', 'Écris le nom de l’organisation.')
      if (![data.firstName, data.lastName, data.email, data.organizationName].some((text) => text.trim())) return form.setError('firstName', 'Écris au moins un nom ou un email.')
    }
    form.transform((all) => ({
      stay_ids: stayIds,
      ...(all.mode === 'existing'
        ? { target_id: all.targetId }
        : {
            new_customer: {
              first_name: all.firstName,
              last_name: all.lastName,
              email: all.email,
              customer_type: all.customerType,
              ...(all.customerType === 'organization' && { organization_name: all.organizationName }),
            },
          }),
    }))
    // Refusé (email déjà pris…) : la fenêtre reste, avec ce qui est tapé ; le
    // message flash dit pourquoi, par-dessus.
    form.post(url, { preserveScroll: true, preserveState: true, onSuccess: (page) => void (page.flash?.alert || onDone()) })
  }

  return (
    <Dialog
      open={open}
      onClose={onClose}
      title={stayIds.length > 1 ? `Assigner ${stayIds.length} séjours à un autre client` : 'Assigner ce séjour à un autre client'}
      footer={
        <>
          <Button small variant="primary" type="submit" form={formId} loading={form.processing}>
            Assigner
          </Button>
          <Button small onClick={onClose}>
            Annuler
          </Button>
        </>
      }
    >
      <form id={formId} className="ui-form" onSubmit={submit} noValidate>
        <ChoiceField
          label="À qui"
          options={[
            { value: 'existing', label: 'Un client existant' },
            { value: 'new', label: 'Un nouveau client' },
          ]}
          value={data.mode}
          onChange={(value) => set('mode', value)}
        />
        {data.mode === 'existing' ? (
          targets ? (
            <SearchableSelect label="Client" options={targets} value={data.targetId} onChange={(value) => set('targetId', value)} error={errors.targetId} placeholder="Nom, organisation ou email…" />
          ) : (
            <Skeleton lines={2} label="Chargement des clients…" />
          )
        ) : (
          <>
            <ChoiceField
              label="Type de client"
              options={[
                { value: 'individual', label: 'Particulier' },
                { value: 'organization', label: 'Organisation' },
              ]}
              value={data.customerType}
              onChange={(value) => set('customerType', value)}
            />
            {data.customerType === 'organization' && <TextField label="Nom de l’organisation" {...bind('organizationName')} />}
            <div className="ui-form-row">
              <TextField label="Prénom" autoComplete="off" {...bind('firstName')} />
              <TextField label="Nom" autoComplete="off" {...bind('lastName')} />
            </div>
            <TextField label="Email" type="email" autoComplete="off" hint="Facultatif." {...bind('email')} />
          </>
        )}
      </form>
    </Dialog>
  )
}
