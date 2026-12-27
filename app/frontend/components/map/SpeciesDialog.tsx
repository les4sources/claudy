import { useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { keep } from '../../utils/visits'
import { Button, Dialog, FormErrors, MultiChoiceField, TextArea, TextField } from '../ui'

export type SpeciesValues = {
  name: string
  latinName: string
  family: string
  hardiness: string
  height: string
  spread: string
  commonNames: string
  wikipediaUrl: string
  notes: string
  exposure: string[]
  edibleParts: string[]
}

type Texts = Exclude<keyof SpeciesValues, 'exposure' | 'edibleParts'>
type Props = { open: boolean; onClose: () => void; species: SpeciesValues; choices: { exposure: string[]; edibleParts: string[] }; url: string }

const options = (values: string[]) => values.map((value) => ({ value, label: value }))

// La fiche botanique d'une espèce, dans un panneau : la page garde sa lecture.
export function SpeciesDialog({ open, onClose, ...form }: Props) {
  return (
    <Dialog kind="drawer" title="Fiche botanique" over={form.species.name} open={open} onClose={onClose}>
      <SpeciesForm {...form} onDone={onClose} />
    </Dialog>
  )
}

function SpeciesForm({ species, choices, url, onDone }: Omit<Props, 'open' | 'onClose'> & { onDone: () => void }) {
  const form = useForm(species)
  const { data, errors, setData } = form
  const text = (field: Texts, label: string, placeholder?: string) => ({
    label,
    placeholder,
    value: data[field],
    error: errors[field],
    onChange: (event: { target: { value: string } }) => setData(field, event.target.value),
  })

  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.transform(({ latinName, commonNames, wikipediaUrl, edibleParts, ...rest }) => ({
      plant_species: { ...rest, latin_name: latinName, common_names: commonNames, wikipedia_url: wikipediaUrl, edible_parts: edibleParts },
    }))
    form.patch(url, { ...keep, onSuccess: onDone })
  }

  return (
    <form className="ui-form" onSubmit={submit} noValidate>
      <FormErrors errors={errors} labels={{ name: 'Nom' }} />
      <div className="ui-mp-2">
        <TextField {...text('name', 'Nom')} required />
        <TextField {...text('latinName', 'Nom latin')} />
        <TextField {...text('family', 'Famille', 'Rosacées')} />
        <TextField {...text('hardiness', 'Rusticité', '-25 °C')} />
        <TextField {...text('height', 'Hauteur', '4 à 6 m')} />
        <TextField {...text('spread', 'Envergure', '3 m')} />
      </div>
      <MultiChoiceField label="Exposition" options={options(choices.exposure)} values={data.exposure} onChange={(values) => setData('exposure', values)} />
      <MultiChoiceField label="Parties comestibles" options={options(choices.edibleParts)} values={data.edibleParts} onChange={(values) => setData('edibleParts', values)} />
      <TextArea {...text('commonNames', 'Autres noms', 'Un par ligne, ou séparés par des virgules')} rows={2} />
      <TextField {...text('wikipediaUrl', 'Page Wikipédia', 'https://fr.wikipedia.org/wiki/…')} type="url" />
      <TextArea {...text('notes', 'Notes')} rows={4} />
      <div className="ui-form-act">
        <Button type="submit" variant="primary" loading={form.processing}>
          Enregistrer
        </Button>
        <Button variant="ghost" onClick={onDone}>
          Annuler
        </Button>
      </div>
    </form>
  )
}
