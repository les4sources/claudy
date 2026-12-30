import { Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { formatCents } from '../../utils/money'
import { Button, DateField, FormActions, FormErrors, FormSection, Money, Notice, TextField, UnsavedGuard } from '../ui'
import { readNumber, shares, type CookState } from './batch'
import { wakeSong } from './banquet/song'

export type BatchCookingFormProps = {
  session: { cookedOn: string; mealsCount: string; notes: string }
  accounts: { id: number; name: string; people: string }[]
  members: {
    id: number
    name: string
    child: boolean
    household: string | null
    selected: boolean
    portions: string
    // La fiche de l'équipe à laquelle l'enregistrement le reliera.
    linkTo: string | null
    // Sans fiche connue : la créer, ou la choisir dans son ménage.
    createUrl: string | null
    householdUrl: string | null
  }[]
  servingPriceCents: number | null
  cookPriceCents: number | null
  urls: { index: string; update: string | null }
}

// LA SAISIE EN CUISINE, sur un téléphone, pendant que les plats refroidissent :
// des PERSONNES par famille (pas des portions), qui a cuisiné, et les totaux
// sous les yeux avant d'enregistrer.
export function BatchCookingForm({ session, accounts, members, servingPriceCents, cookPriceCents, urls }: BatchCookingFormProps) {
  const form = useForm({
    ...session,
    servings: Object.fromEntries(accounts.map((account) => [account.id, account.people])) as Record<number, string>,
    // Une part déjà enregistrée est tenue pour voulue, zéro compris : elle ne se recalcule pas.
    cooks: Object.fromEntries(
      members.map((member) => [member.id, { selected: member.selected, typed: member.selected ? member.portions || '0' : null }]),
    ) as Record<number, CookState>,
  })
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const set = (change: Partial<typeof data>) => {
    form.setData((before) => ({ ...before, ...change }))
    form.clearErrors()
  }
  const setCook = (id: number, cook: CookState) => set({ cooks: { ...data.cooks, [id]: cook } })

  const people = Object.values(data.servings).reduce((sum, text) => sum + readNumber(text), 0)
  // Une case vidée pendant la frappe ne fait pas tomber l'aperçu à zéro.
  const meals = readNumber(data.mealsCount) || 1
  const parts = shares(data.cooks, people)
  const dueTo = (id: number) => Math.round(readNumber(parts[id] ?? '') * (cookPriceCents ?? 0))
  const due = members.reduce((sum, member) => sum + dueTo(member.id), 0)

  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.transform((all) => ({
      batch_cooking_session: { cooked_on: all.cookedOn, meals_count: all.mealsCount, notes: all.notes },
      servings: all.servings,
      cooks: Object.fromEntries(Object.entries(shares(all.cooks, people)).map(([id, portions]) => [id, { selected: '1', portions }])),
    }))
    if (urls.update) form.patch(urls.update, { preserveScroll: true })
    else {
      if (Object.values(data.cooks).some((cook) => cook.selected)) wakeSong()
      form.post(urls.index, { preserveScroll: true })
    }
  }

  return (
    <>
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={{ base: 'La session' }} />
        {(servingPriceCents === null || cookPriceCents === null) && (
          <Notice tone="todo" title="Aucun tarif ne couvre cette date">
            Ajoute une version des tarifs du batch cooking dans Paramètres › Tarifs avant d’enregistrer.
          </Notice>
        )}
        <FormSection title="La session" hint="Chaque famille prend tous les repas préparés : tu ne le dis qu’une fois.">
          <div className="ui-form-row">
            <DateField label="Date" required value={data.cookedOn} onChange={(event) => set({ cookedOn: event.target.value })} />
            <TextField
              label="Repas préparés"
              required
              inputMode="numeric"
              value={data.mealsCount}
              onChange={(event) => set({ mealsCount: event.target.value })}
            />
          </div>
          <TextField label="Note" value={data.notes} placeholder="Facultatif" onChange={(event) => set({ notes: event.target.value })} />
        </FormSection>
        <FormSection
          title="Les familles servies"
          hint={`Combien de personnes dans chaque famille, à ${formatCents(servingPriceCents ?? 0)} par personne et par repas. Laisse vide une famille qui n’a rien reçu.`}
        >
          {accounts.length === 0 ? (
            <p className="ui-empty">Aucun compte de ménage actif.</p>
          ) : (
            <ul className="ui-bc">
              {accounts.map((account) => (
                <li key={account.id}>
                  <span className="ui-bc-n">
                    <b>{account.name}</b>
                  </span>
                  <TextField
                    label={`Personnes servies, ${account.name}`}
                    hideLabel
                    inputMode="numeric"
                    placeholder="0"
                    value={data.servings[account.id] ?? ''}
                    onChange={(event) => set({ servings: { ...data.servings, [account.id]: event.target.value } })}
                  />
                </li>
              ))}
              <li className="ui-bc-total">
                <span>
                  Total facturé
                  <small>
                    {people} personne{people > 1 ? 's' : ''} × {meals} repas
                  </small>
                </span>
                <Money cents={Math.round(meals * people * (servingPriceCents ?? 0))} strong />
              </li>
            </ul>
          )}
        </FormSection>
        <FormSection
          title="Qui a cuisiné"
          hint={`${formatCents(cookPriceCents ?? 0)} par personne servie, à parts égales entre les cuisiniers, quel que soit le nombre de repas. Chaque part se corrige à la main.`}
        >
          {members.length === 0 ? (
            <p className="ui-empty">Aucun membre de ménage présent à cette date.</p>
          ) : (
            <ul className="ui-bc">
              {members.map((member) => {
                const cook = data.cooks[member.id]
                return (
                  <li key={member.id}>
                    <label className="ui-checkbox ui-bc-n">
                      <input
                        type="checkbox"
                        checked={cook.selected}
                        disabled={member.createUrl !== null}
                        // Décocher rend la part au partage : recocher repart de zéro.
                        onChange={(event) => setCook(member.id, { selected: event.target.checked, typed: null })}
                      />
                      <span>
                        <b>{member.name}</b>
                        <small>{[member.child && 'Enfant', member.household].filter(Boolean).join(' · ')}</small>
                        {cook.selected && member.linkTo && <small>Sera relié à la fiche « {member.linkTo} » de l’équipe</small>}
                      </span>
                    </label>
                    {member.createUrl ? (
                      <span className="ui-bc-links">
                        <a className="ui-card-link" href={member.createUrl}>
                          Créer sa fiche pour pouvoir payer {member.name}
                        </a>
                        {member.householdUrl && (
                          <a className="ui-card-link" href={member.householdUrl}>
                            Choisir une fiche existante
                          </a>
                        )}
                      </span>
                    ) : (
                      cook.selected && (
                        <>
                          <Money cents={dueTo(member.id)} />
                          <TextField
                            label={`Part de ${member.name}`}
                            hideLabel
                            inputMode="decimal"
                            placeholder="0"
                            value={parts[member.id]}
                            onChange={(event) => setCook(member.id, { selected: true, typed: event.target.value })}
                          />
                        </>
                      )
                    )}
                  </li>
                )
              })}
              <li className="ui-bc-total">
                <span>Total dû aux cuisiniers</span>
                <Money cents={due} strong />
              </li>
            </ul>
          )}
        </FormSection>
        <p className="ui-hint">
          Enregistrer écrit les charges des familles et les crédits des cuisiniers. Revenir sur la session les met à jour, sauf ce qu’un décompte émis a figé.
        </p>
        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            Enregistrer la session
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.index}>
            Annuler
          </Link>
        </FormActions>
      </form>
    </>
  )
}
