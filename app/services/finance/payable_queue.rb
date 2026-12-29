module Finance
  # La file de ce que la maison doit (epic #240, phase 4) — sortie du contrôleur
  # « À payer » pour que la trésorerie lise la MÊME file : deux listes de dettes
  # finiraient par ne plus dire la même chose, et la projection mentirait sans
  # que l'écran « À payer » le montre.
  #
  # Elle liste les factures d'achat `to_pay`, depuis l'epic #241 phase 3 les notes
  # de frais et de mission `processing` — celles dont la pièce est émise et dont
  # l'argent n'est pas encore sorti — et depuis l'epic #248 phase 3 les relevés
  # de dépôt-vente à virer, et depuis les epics #245 et #244 phase 3 les parts
  # d'organisateurs d'événements réglés et les relevés de rémunération des
  # porteurs d'activité, et depuis le 2026-10-30 les relevés de partage de
  # revenus émis (la tiny house) et les comptes de membres en crédit (les
  # cuisiniers du batch cooking). Les dettes restantes se brancheront ICI de la même
  # façon, dans `rows`, sans toucher aux vues : c'est tout l'intérêt du contrat
  # `Payable`.
  class PayableQueue
    # `legal_entity` (2026-10-30) : la file d'UNE structure — le filtre
    # « Structure » de l'écran. Sans elle, toutes les structures, comme avant :
    # la trésorerie et « À faire » lisent la file entière.
    def initialize(legal_entity: nil)
      @legal_entity = legal_entity
    end

    # Triées par ÉCHÉANCE, les sans-échéance en dernier : c'est l'ordre dans
    # lequel on paie, pas l'ordre de saisie.
    def rows
      @rows ||= (invoices + expense_reports + consignment_reports + event_settlement_lines + carrier_statements +
                 revenue_share_statements + member_payables)
                .then { |rows| @legal_entity ? rows.select { |row| row.payable_legal_entity == @legal_entity } : rows }
                .sort_by { |row| [row.payable_due_on || Date.new(9999, 1, 1), row.class.name, row.id] }
    end

    # Les paiements de l'échéancier comptable dont la pièce n'est pas encore
    # encodée (le précompte immobilier avant l'avertissement-extrait de rôle).
    # Ce ne sont PAS des payables : sans facture, ni montant sûr ni écriture — ils
    # restent donc hors du total, dans leur propre encart. Une fois la facture
    # encodée et liée, c'est elle qui entre dans la file, avec son échéance.
    def expected_payments
      deadlines = ComplianceDeadline.outstanding.payments
      deadlines = deadlines.for_entity(@legal_entity.id) if @legal_entity
      deadlines.where(purchase_invoice_id: nil)
               .where(due_on: ..(Date.current + ComplianceDeadlinesController::SOON_DAYS * 2))
               .includes(compliance_obligation: :legal_entity)
               .ordered
               .to_a
    end

    private

    # Les parts d'organisateurs d'événements réglés (epic #245, phase 3). Un
    # règlement passe `paid` quand toutes ses parts sont soldées : ici on ne
    # garde donc que ce qui n'a pas encore été viré.
    def event_settlement_lines
      EventSettlementLine.joins(:event_settlement)
                         .where(event_settlements: { status: "issued" })
                         .where(purchase_invoice_id: nil)
                         .includes(:human, :third_party, :cash_allocations, event_settlement: :event)
                         .to_a
                         .reject(&:payable_settled?)
    end

    # Les relevés de porteurs d'activité ÉMIS (epic #244, phase 3). Un relevé
    # brouillon n'est pas une dette : il n'a ni écriture ni total figé.
    def carrier_statements
      CarrierStatement.awaiting_payment
                      .includes(:human, :cash_allocations)
                      .to_a
                      .reject(&:payable_settled?)
    end

    # Les relevés de partage de revenus ÉMIS : l'écriture a crédité le 440000
    # du bénéficiaire. Un brouillon n'est pas une dette, un relevé marqué payé
    # non plus.
    def revenue_share_statements
      RevenueShareStatement.awaiting_payment
                           .includes(:cash_allocations, :lodging, :revenue_share_agreement)
                           .to_a
                           .reject(&:payable_settled?)
    end

    # Les comptes de membres créditeurs — les cuisiniers du batch cooking, que
    # l'écran Batch cooking listait seul. Ils sont à la Fondation.
    def member_payables
      foundation = LegalEntity.find_by(form: "foundation")
      Finance::MemberPayables.new.rows.map { |row| Finance::MemberPayable.new(row, legal_entity: foundation) }
    end

    def invoices
      PurchaseInvoice.payable
                     .includes(:third_party, :legal_entity, :cash_allocations, compliance_deadlines: :compliance_obligation)
                     .to_a
    end

    # Les relevés de dépôt-vente en mode VIREMENT, vérifiés et comptabilisés
    # (epic #248, phase 3). Ceux dont l'artisan facture n'y sont pas : leur dette
    # est portée par la facture d'achat, déjà listée plus haut — les compter deux
    # fois gonflerait le total à payer d'autant.
    def consignment_reports
      ConsignmentReport.awaiting_settlement
                       .includes(:consignor, :legal_entity, :cash_allocations)
                       .to_a
                       .select(&:awaiting_transfer?)
                       .reject(&:payable_settled?)
    end

    # `processing` = la pièce est émise, l'argent n'est pas sorti. Une note
    # `recorded` n'a pas encore d'écriture : la payer n'aurait rien à solder.
    #
    # Les notes déjà soldées sont écartées ici et non par un statut : le passage
    # en `paid` est un `after_commit` du rapprochement, et une note couverte mais
    # pas encore rafraîchie n'a rien à faire dans la file du mercredi matin.
    def expense_reports
      ExpenseReport.to_pay
                   .includes(:human, :legal_entity, :expense_lines, :cash_allocations)
                   .to_a
                   .reject(&:payable_settled?)
    end
  end
end
