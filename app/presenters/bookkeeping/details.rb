module Bookkeeping
  # Ce qu'il y a derrière un montant de la Comptabilité (demande de Gaëlle,
  # 2026-12-29) : partout où un écran montre une somme, on peut ouvrir ce qui
  # la compose, jusqu'à l'écriture. Une adresse par somme, bâtie par l'écran
  # avec `Details.path`, lue par `Finance::AmountDetailsController`.
  #
  # Une somme dont les parts sont DÉJÀ à l'écran (le total d'une colonne) n'a
  # pas besoin d'adresse : la page passe ses lignes à `Amount` (React).
  module Details
    KINDS = {
      "ecritures" => "Ledger",
      "tresorerie" => "Cash",
      "sejours" => "Stays",
      "paiements" => "Payments",
      "stripe" => "Stripe",
      "tva" => "Vat",
      "listing-tva" => "VatCustomer"
    }.freeze

    def self.build(kind, params, view:)
      const_get(KINDS.fetch(kind) { raise ActiveRecord::RecordNotFound }).new(params, view: view)
    end

    # Les filtres vides se taisent ; une liste s'écrit « 12,15 ».
    def self.path(view, kind, **params)
      filters = params.transform_values { |value| value.is_a?(Array) ? value.join(",").presence : value.presence }.compact
      view.finance_amount_detail_path(kind, filters)
    end

    # Un détail dont l'écran connaît déjà les parts : il voyage avec la page.
    # Une part peut à son tour s'ouvrir (`detail:`).
    def self.parts(title, rows, over: nil, note: nil)
      { title: title, over: over, note: note, rows: rows.compact.each_with_index.map { |row, index| row.merge(key: index.to_s) } }
    end

    def self.part(label, cents, **more) = { label: label, cents: cents, **more }
  end
end
