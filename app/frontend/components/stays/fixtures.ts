// Un séjour inventé, pour les tests de la fiche.
import type { Sheet } from './types'

const note = { html: null, url: '/note', edited: null }

export const sheetOf = (over: Partial<Sheet> = {}): Sheet => ({
  id: 12,
  over: 'Séjour #12 · La Chevêche',
  title: 'Famille Exemple',
  platform: null,
  when: 'Lundi 3 → mercredi 5 août · 2 nuits',
  canceled: false,
  step: 0,
  deposit: 'acompte demandé',
  deadline: null,
  tags: [],
  facts: { arrival: 'Lun 3', departure: 'Mer 5', people: '2 adultes', customer: 'Famille Exemple', customerUrl: '/customers/4', visit: null },
  contact: { phone: null, email: 'famille@example.com', noEmail: false, pageUrl: null },
  pendingChange: null,
  money: {
    total: '200 €', waiting: null, progress: 0, due: '200 €', payments: [],
    methods: [{ value: 'bank_transfer', label: 'Virement' }, { value: 'cash', label: 'Liquide' }],
    defaultMethod: 'bank_transfer', url: '/stays/12/payments', voucher: null,
  },
  composition: [],
  activities: { toConfirm: 0, outcomesUrl: '/outcomes', wishes: [], wishNote: '', wishUrl: '/wishes', catalogue: [], defaultDate: null, defaultPeople: null, tellsCustomer: false, bookings: [], removed: [], url: '/activities' },
  timeline: [],
  kitchen: { newUrl: '/kitchen/new', url: '/kitchen', uncovered: [], orders: [] },
  services: { total: null, lines: [], catalogue: [], url: '/services' },
  cautions: { url: '/cautions', items: [] },
  parties: { configured: true, url: '/parties', syncUrl: null, items: [] },
  bar: { total: null, lines: [], photos: 0, url: '/bar' },
  notes: { internal: note, public: note },
  billing: {
    transfer: null,
    status: { value: 'none', options: [{ value: 'none', label: 'Non requise' }, { value: 'requested', label: 'À fournir' }], url: '/invoice' },
    note,
    reassign: { url: '/reassign', searchUrl: '/customers/search', firstName: null, lastName: null, phone: null, group: null },
  },
  reporting: { value: '', options: [{ value: 'family', label: 'Famille' }], url: '/category' },
  actions: {
    status: 'pending', hint: 'Confirmer envoie l’email.', editUrl: '/stays/12/edit', duplicateUrl: '/stays/new?duplicate_from=12',
    statusUrl: '/stays/12/update_status', preConfirmUrl: '/pre', refuseUrl: '/refuse', email: null, past: null,
  },
  editor: { directUploadUrl: '/up', blobUrlTemplate: '/blob/:signed_id/:filename' },
  ...over,
})
