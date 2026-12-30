# La barre de la Comptabilité (Michael, 2026-11-12) : sa composition, que
# `SubnavHelper` met en forme et que la palette ⌘K fouille.
#
# Une entrée : [libellé, chemin, écrans qui l'allument]. Un écran est un
# `controller_path`, ou `controller_path#action` quand une action est sa propre
# file (« À affecter » dans le journal de trésorerie). Écrits en toutes lettres
# plutôt que déduits du chemin : un écran comme la caisse en mobilise deux
# (feuille, comptages) et doit rester allumé sur les deux.
module AccountingNavHelper
  # Les files qu'on vide chaque semaine : en entrées directes, un clic.
  def accounting_nav_direct
    [
      ["À faire", finance_accounting_path, %w[finance/accounting]],
      ["Boîte mail", finance_mail_messages_path, %w[finance/mail_messages]],
      ["À affecter", finance_unallocated_cash_entries_path, %w[finance/cash_entries#unallocated]],
      ["Achats", finance_purchase_invoices_path, %w[finance/purchase_invoices]],
      ["À payer", finance_payables_path, %w[finance/payables]],
      ["Ventes", finance_sales_invoices_path, %w[finance/sales_invoices]]
    ]
  end

  # Ce qu'on ouvre une fois par mois tient dans un menu, les réglages en
  # dernier : [libellé, identifiant, entrées].
  def accounting_nav_groups
    [
      ["Reversements", "reversements", [
        ["Notes de frais", finance_expense_reports_path, %w[finance/expense_reports]],
        ["Porteurs", finance_carrier_statements_path, %w[finance/carrier_statements]],
        ["Dépôt-vente", finance_consignment_reports_path, %w[finance/consignment_reports]],
        ["Partages de revenus", finance_revenue_share_agreements_path,
         %w[finance/revenue_share_agreements finance/revenue_share_statements]]
      ]],
      ["Banque", "banque", [
        ["Journal de trésorerie", finance_cash_entries_path, %w[finance/cash_entries finance/cash_reallocations]],
        ["Relevés CODA", finance_coda_imports_path, %w[finance/coda_imports]],
        ["Rapprochement bancaire", finance_bank_reconciliation_path, %w[finance/bank_reconciliations]],
        ["Virements internes", finance_internal_transfers_path, %w[finance/internal_transfers]],
        ["Caisse", finance_cash_sheet_path, %w[finance/cash_sheet finance/cash_counts]],
        ["Stripe", finance_stripe_path, %w[finance/stripe finance/stripe_category_mappings]],
        ["Coût d'encaissement", finance_collection_cost_path, %w[finance/collection_cost]],
        ["Solde et prévisions", finance_treasury_path, %w[finance/treasury]]
      ]],
      ["Livres", "livres", [
        ["Revue de l'année", finance_year_review_path, %w[finance/year_reviews]],
        ["Grand livre", finance_ledger_path, %w[finance/ledger]],
        ["Journaux", finance_journals_path, %w[finance/journals finance/journal_entries]],
        ["Opérations diverses", finance_manual_entries_path, %w[finance/manual_entries]],
        ["Balance", finance_trial_balance_path, %w[finance/trial_balance]],
        ["Balance tiers", finance_third_party_balance_path, %w[finance/third_party_balance]],
        ["Lettrage", finance_letterings_path, %w[finance/letterings]],
        ["Analytique", finance_analytic_balance_path, %w[finance/analytic_balance]],
        ["Budget", finance_budget_path, %w[finance/budgets]],
        ["Immobilisations", finance_fixed_assets_path, %w[finance/fixed_assets]],
        ["Dettes et litiges", finance_liabilities_path, %w[finance/liabilities]]
      ]],
      ["Clôture", "cloture", [
        ["Arrêté du mois", finance_monthly_close_path, %w[finance/monthly_close]],
        ["Échéancier", finance_compliance_deadlines_path, %w[finance/compliance_deadlines finance/compliance_obligations]],
        ["Montants reportés", finance_carried_items_path, %w[finance/carried_items]],
        ["Exercices", finance_fiscal_years_path, %w[finance/fiscal_years]],
        ["TVA", finance_vat_returns_path, %w[finance/vat_returns finance/vat_listings]],
        ["Comptes annuels", finance_annual_accounts_path, %w[finance/annual_accounts finance/annual_minutes]],
        ["Export comptable", finance_accountant_export_path, %w[finance/accountant_exports]],
        ["Contrôle croisé", finance_cross_check_path, %w[finance/cross_check]]
      ]],
      # Les réglages : ce qu'on installe une fois et qu'on corrige rarement.
      ["Réglages", "reglages", [
        ["Plan comptable", finance_general_accounts_path, %w[finance/general_accounts]],
        ["Comptes de trésorerie", finance_cash_accounts_path, %w[finance/cash_accounts]],
        ["Tiers", finance_third_parties_path, %w[finance/third_parties]],
        ["Règles d'affectation", finance_allocation_rules_path, %w[finance/allocation_rules]],
        ["Charges fixes", finance_recurring_expenses_path, %w[finance/recurring_expenses]],
        ["Motifs de caisse", finance_cash_motifs_path, %w[finance/cash_motifs]]
      ]]
    ]
  end

  # Les compteurs de la barre : ce qui attend dans chaque file, `nil` quand
  # rien n'attend (pas de « 0 » qui fait du bruit). Un menu porte la somme de
  # ses entrées. Calculés une fois par page.
  def accounting_nav_counts
    @accounting_nav_counts ||= {
      "Boîte mail" => MailMessage.pending.count,
      "À affecter" => CashEntry.pending.count,
      "Achats" => PurchaseInvoice.with_status("to_process").count,
      "À payer" => Finance::PayableQueue.new.rows.size,
      "Notes de frais" => ExpenseReport.with_status("recorded").count,
      "Porteurs" => CarrierStatement.draft.count
    }.transform_values { |n| n.positive? ? n : nil }
  end

  def accounting_nav_count(label) = accounting_nav_counts[label]

  # L'entrée allumée : celle qui nomme l'action exacte l'emporte sur celle qui
  # nomme tout le contrôleur (« À affecter » plutôt que le journal).
  def accounting_nav_current_label
    return @accounting_nav_current_label if defined?(@accounting_nav_current_label)

    entries = accounting_nav_direct + accounting_nav_groups.flat_map(&:last) + [accounting_nav_guide]
    exact = entries.find { |(_, _, ctrls)| ctrls.include?("#{controller_path}##{action_name}") }
    @accounting_nav_current_label = (exact || entries.find { |(_, _, ctrls)| ctrls.include?(controller_path) })&.first
  end

  def accounting_nav_group_count(entries)
    total = entries.sum { |(label, _, _)| accounting_nav_counts[label].to_i }
    total.positive? ? total : nil
  end

  # Le guide (2026-10-17) : à part, au bout de la barre. Ce n'est pas un
  # circuit de travail mais l'endroit où l'on revient quand un mot arrête.
  def accounting_nav_guide = ["Guide", finance_guide_path, %w[finance/guide]]

  # Une ligne sous chaque libellé (2026-10-17) : « CODA » ou « Tiers » ne disent
  # rien à qui démarre. Par libellé plutôt que dans les entrées, pour que leur
  # forme [libellé, chemin, contrôleurs] reste celle que la spec recense.
  NAV_HINTS = {
    "À faire" => "Les files de travail, dans l'ordre du circuit",
    "Arrêté du mois" => "Vérifier puis fermer le mois",
    "Échéancier" => "Les dates légales à tenir",
    "Journaux" => "Toutes les écritures, journal par journal, et leur fiche",
    "Comptes de trésorerie" => "Les comptes en banque et leur IBAN",
    "Règles d'affectation" => "Les propositions automatiques d'affectation",
    "Caisse" => "La feuille d'espèces et les comptages",
    "Stripe" => "Les paiements par carte et leurs catégories",
    "Coût d'encaissement" => "Ce que coûtent les commissions Stripe",
    "Achats" => "Les factures des fournisseurs et leur statut",
    "À payer" => "Les virements à faire, par échéance",
    "Dettes et litiges" => "Ce qu'on doit sans facture",
    "Charges fixes" => "Les dépenses qui reviennent, pour prévoir",
    "Tiers" => "Fournisseurs, clients et prêteurs",
    "Ventes" => "Les factures émises et leur paiement",
    "Opérations diverses" => "Les écritures tapées à la main : régularisations, extournes",
    "Notes de frais" => "Rembourser ce qu'une personne a avancé",
    "Porteurs" => "Rémunérer les porteurs d'activité",
    "Dépôt-vente" => "Régler les artisans",
    "Partages de revenus" => "Reverser la part d'un hébergement",
    "Revue de l'année" => "Relire chaque compte de l'année et corriger sur place",
    "Grand livre" => "Toutes les écritures d'un compte",
    "Balance" => "Le total de chaque compte",
    "Lettrage" => "Pointer chaque facture avec ce qui la paie, tiers par tiers",
    "Balance tiers" => "Ce qu'on doit à chaque fournisseur, ce que chaque client doit",
    "Analytique" => "Ce que chaque pôle rapporte et coûte",
    "TVA" => "Les grilles de chaque trimestre et le listing clients",
    "Comptes annuels" => "Bilan et compte de résultats, au format BNB",
    "Immobilisations" => "Les biens durables et leurs amortissements",
    "Export comptable" => "Tout un exercice, en fichiers pour le comptable",
    "Budget" => "Ce qu'on prévoit, pôle par pôle et compte par compte",
    "Contrôle croisé" => "L'argent encaissé face aux séjours facturés",
    "Guide" => "Le mode d'emploi et le lexique",
    "Journal de trésorerie" => "Tous les mouvements de banque, de caisse et de Stripe",
    "Relevés CODA" => "Déposer les relevés de la banque",
    "Rapprochement bancaire" => "Le solde des relevés contre le grand livre, et de quoi l'écart est fait",
    "Virements internes" => "L'argent parti d'un compte et pas encore arrivé sur l'autre",
    "Solde et prévisions" => "Ce qu'il y a en banque, ce qui va rentrer et sortir",
    "Montants reportés" => "Ce que l'année d'avant a laissé, et ce qui le solde",
    "Exercices" => "Ouvrir, clôturer, l'à-nouveau",
    "Plan comptable" => "Les comptes dans lesquels on range chaque montant",
    "Motifs de caisse" => "Les raisons d'une entrée ou d'une sortie d'espèces",
    "Boîte mail" => "Les factures reçues par mail, à classer",
    "À affecter" => "Les mouvements à expliquer, ligne par ligne"
  }.freeze

  def accounting_nav_hint(label) = NAV_HINTS[label]
end
