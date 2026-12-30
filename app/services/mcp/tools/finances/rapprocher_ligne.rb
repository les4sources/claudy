module Mcp
  module Tools
    module Finances
      # Les rapprochements de la file « À affecter » (CashEntriesController) :
      # une ligne bancaire qui paie une facture, rembourse une note de frais,
      # solde un relevé de porteur ou de dépôt-vente, règle le compte d'un habitant, vire à un membre son crédit, paie un
      # séjour, une facture de vente ou porte un versement Stripe. Chaque fois,
      # l'affectation et le document avancent ensemble ou pas du tout.
      class RapprocherLigne < Ecriture
        include Commun

        AVEC = {
          "facture_achat" => "payer une facture d'achat « à payer » (ligne sortante), ou rapprocher le remboursement d'une note de crédit fournisseur « à rembourser » (ligne entrante) ; `facture`, `montant` facultatif",
          "note_de_frais" => "rembourser une note en traitement (ligne sortante ; `note`, `montant` facultatif)",
          "releve_porteur" => "payer un relevé de porteur d'activité émis, aussi quand le porteur a été payé sur " \
                              "facture, en un ou plusieurs virements (ligne sortante ; `releve`, `montant` facultatif)",
          "releve_depot_vente" => "payer le relevé d'un artisan du dépôt-vente réglé par virement (ligne sortante ; " \
                                  "`releve`, `montant` facultatif)",
          "virement_membre" => "virer à un membre le crédit de son compte courant (ligne sortante ; `compte`, `montant` facultatif)",
          "reglement_membre" => "encaisser le règlement d'un habitant sur son compte courant (ligne entrante ; `compte`, " \
                                "`poste` et `montant` facultatifs)",
          "reglement_deja_encode" => "relier au compte d'un habitant un virement dont le règlement est DÉJÀ au grand " \
                                     "livre (reprise) : affecte la ligne en 400000 sans second règlement (ligne entrante ; " \
                                     "`compte`, `montant` facultatif)",
          "sejour" => "ventiler le paiement d'un séjour selon son devis (ligne entrante ; `sejour`, `montant` facultatif : " \
                      "sans lui, tout ce que la ligne porte encore ; le reste s'affecte ensuite avec affecter_ligne)",
          "facture_vente" => "encaisser une facture de vente du registre (ligne entrante ; `facture_vente`, `montant` " \
                             "facultatif : sans lui, ce qui reste dû dans la limite de la ligne ; une facture payée en deux " \
                             "virements se rapproche deux fois, un virement qui solde deux factures se rapproche de l'une puis " \
                             "de l'autre). Facture passée au journal Ventes : la ligne s'impute sur le 400000 du tiers ; " \
                             "facture de séjour : la recette est ventilée selon le séjour. Une note de crédit non imputée se " \
                             "rembourse depuis une ligne sortante",
          "versement_stripe" => "rapprocher un versement Stripe de la banque (ligne entrante ; un prélèvement de Stripe, ligne sortante ; `versement_stripe`)"
        }.freeze

        tool "rapprocher_ligne",
             title: "Rapprocher une ligne de trésorerie",
             description: "Rapproche une ligne de la file « À affecter » de ce qu'elle paie : " \
                          "#{AVEC.map { |cle, sens| "#{cle} = #{sens}" }.join(' ; ')}. Les pistes se lisent dans " \
                          "fiche_ligne_tresorerie. La ligne se comptabilise dès qu'elle est entièrement affectée.",
             schema: {
               properties: {
                 ligne: LIGNE,
                 avec: { type: "string", enum: AVEC.keys },
                 facture: FACTURE,
                 note: NOTE,
                 releve: { type: %w[integer string],
                          description: "Pour releve_porteur : le relevé (#16 ou ACT-16-202601). Pour releve_depot_vente : " \
                                       "le relevé (#1 ou DV-202610-1)." },
                 compte: COMPTE,
                 poste: POSTE.merge(description: "Pour reglement_membre : le poste payé. Défaut : celui que devine Claudy."),
                 montant: MONTANT.merge(description: "Montant à imputer, si ce n'est pas tout ce que la ligne peut porter."),
                 sejour: { type: %w[integer string], description: "Le séjour (#1234)." },
                 facture_vente: { type: %w[integer string], description: "La facture de vente (#id ou numéro)." },
                 versement_stripe: { type: %w[integer string], description: "Le versement Stripe (#id)." }
               },
               required: %w[ligne avec]
             }

        private

        def planifier(arguments)
          entry = ligne!(arguments["ligne"])
          avec = arguments["avec"].to_s
          raise Error, "avec : #{AVEC.keys.join(', ')}." unless AVEC.key?(avec)
          raise Error, "Cette ligne est exclue." if entry.status == "excluded"
          if entry.posted?
            if avec == "facture_achat"
              raise Error, "Cette ligne est comptabilisée. Si elle est au 440000 sans facture, relie-la depuis la facture " \
                           "(geste_facture_achat relier_paiement) ; sinon annule d'abord sa passation."
            end
            raise Error, "Cette ligne est comptabilisée : annule d'abord sa passation."
          end

          cible, quoi = cible!(avec, arguments)
          montant = arguments["montant"].present? ? cents!(arguments["montant"], "montant").abs : nil
          donnees = { id: entry.id, avec: avec, cible: cible.id, montant: montant,
                      poste: arguments["poste"].present? ? poste!(arguments["poste"]) : nil }

          apres = simuler { rapprocher(CashEntry.find(entry.id), donnees) }
          resume = [ligne_tresorerie(entry), "Rapprocher de #{quoi}#{" pour #{euros(montant)}" if montant}", "Après : #{apres}"]
          resume << "Un email « note payée » partira au membre une fois la note couverte." if avec == "note_de_frais"
          resume << deja_au_grand_livre(cible, montant || entry.remaining_cents) if avec == "reglement_deja_encode"
          Plan.new(resume: resume.join("\n"),
                   empreinte: [etat_de(entry), etat_de(cible), entry.cash_allocations.map(&:id).sort, signature(arguments)],
                   donnees: donnees)
        end

        def appliquer(plan)
          rapprocher(CashEntry.find(plan.donnees[:id]), plan.donnees)
        end

        # Ce mode ne crée pas de règlement : il faut qu'il existe déjà. L'aperçu
        # montre ceux du même montant, ou prévient qu'il n'y en a aucun.
        def deja_au_grand_livre(compte, cents)
          reglements = compte.account_entries.where(amount_cents: -cents).order(:entry_date).to_a
          return "Attention : aucun règlement de #{euros(cents)} au grand livre de #{compte.name}. Vérifie avant de confirmer." if reglements.empty?

          "Au grand livre : #{reglements.map { |r| "#{I18n.l(r.entry_date)} #{r.flow_label} « #{r.label} »" }.join(' ; ')}"
        end

        def cible!(avec, arguments)
          case avec
          when "facture_achat"
            facture = facture!(arguments["facture"])
            [facture, ligne_facture(facture)]
          when "note_de_frais"
            note = note!(arguments["note"])
            [note, ligne_note(note)]
          when "releve_porteur"
            releve = releve_porteur!(arguments["releve"])
            [releve, ligne_releve_porteur(releve)]
          when "releve_depot_vente"
            releve = releve_depot_vente!(arguments)
            [releve, ligne_releve_depot(releve)]
          when "virement_membre", "reglement_membre", "reglement_deja_encode"
            compte = compte!(arguments["compte"])
            [compte, "#{compte.name} (#{postes_dus(compte)})"]
          when "sejour"
            raise Error, "Donne le séjour." if arguments["sejour"].blank?

            stay = Stay.find_by(id: id!(arguments["sejour"], "séjour")) || raise(Error, "Aucun séjour ##{arguments['sejour']}.")
            [stay, "séjour ##{stay.id} — #{stay.decorate.display_name} (#{stay.arrival_date} → #{stay.departure_date})"]
          when "facture_vente"
            raise Error, "Donne la facture de vente." if arguments["facture_vente"].blank?

            facture = facture_vente!(arguments["facture_vente"].is_a?(Integer) ? "##{arguments['facture_vente']}" : arguments["facture_vente"])
            [facture, "#{facture.label} · #{facture.customer_name} · #{euros(facture.total_cents)} · #{facture.status_label} · " \
                      "reste dû #{euros(facture.remaining_cents)}"]
          when "versement_stripe"
            raise Error, "Donne le versement Stripe." if arguments["versement_stripe"].blank?

            versement = StripePayout.find_by(id: id!(arguments["versement_stripe"], "versement")) ||
                        raise(Error, "Aucun versement Stripe ##{arguments['versement_stripe']}.")
            [versement, "#{versement.kind_label.downcase_first} #{versement.account_label} de #{euros(versement.amount_cents)} du #{versement.arrival_date}"]
          end
        end

        def rapprocher(entry, d)
          metier! do
            case d[:avec]
            when "facture_achat"
              ::Finance::RecordInvoicePayment.new(purchase_invoice: PurchaseInvoice.find(d[:cible]), cash_entry: entry,
                                                  amount_cents: d[:montant], whodunnit: whodunnit).run!
              facture = PurchaseInvoice.find(d[:cible])
              "#{ligne_tresorerie(entry.reload)}\n#{facture.payable_label} : reste #{euros(facture.remaining_cents)}"
            when "note_de_frais"
              ::Finance::RecordExpenseReportPayment.new(expense_report: ExpenseReport.find(d[:cible]), cash_entry: entry,
                                                        amount_cents: d[:montant], whodunnit: whodunnit).run!
              note = ExpenseReport.find(d[:cible])
              "#{ligne_tresorerie(entry.reload)}\n#{note.payable_label} : reste #{euros(note.remaining_cents)}"
            when "releve_porteur"
              ::Finance::RecordCarrierStatementPayment.new(carrier_statement: CarrierStatement.find(d[:cible]), cash_entry: entry,
                                                           amount_cents: d[:montant], whodunnit: whodunnit).run!
              releve = CarrierStatement.find(d[:cible])
              "#{ligne_tresorerie(entry.reload)}\n#{releve.payable_label} : reste #{euros(releve.remaining_cents)}#{' · soldé, il passe « payé »' if releve.payable_settled?}"
            when "releve_depot_vente"
              ::Finance::RecordConsignmentReportPayment.new(consignment_report: ConsignmentReport.find(d[:cible]), cash_entry: entry,
                                                            amount_cents: d[:montant], whodunnit: whodunnit).run!
              releve = ConsignmentReport.find(d[:cible])
              "#{ligne_tresorerie(entry.reload)}\n#{releve.payable_label} : reste #{euros(releve.remaining_cents)}#{' · soldé, il passe « réglé »' if releve.payable_settled?}"
            when "virement_membre"
              ::Finance::RecordMemberPayout.new(member_account: MemberAccount.find(d[:cible]), cash_entry: entry,
                                                amount_cents: d[:montant], whodunnit: whodunnit).run!
              compte = MemberAccount.find(d[:cible])
              "#{ligne_tresorerie(entry.reload)}\n#{compte.name} : #{postes_dus(compte)}"
            when "reglement_membre"
              reglement = ::Finance::RecordMemberSettlement.new(member_account: MemberAccount.find(d[:cible]), cash_entry: entry,
                                                                amount_cents: d[:montant], flow: d[:poste], whodunnit: whodunnit)
              reglement.run!
              compte = MemberAccount.find(d[:cible])
              relie = reglement.linked_existing? ? "\nRelié au règlement déjà sur le compte, sans second règlement." : ""
              "#{ligne_tresorerie(entry.reload)}#{relie}\n#{compte.name} : #{postes_dus(compte)}"
            when "reglement_deja_encode"
              ::Finance::RecordMemberSettlement.new(member_account: MemberAccount.find(d[:cible]), cash_entry: entry,
                                                    amount_cents: d[:montant], whodunnit: whodunnit,
                                                    already_recorded: true).run!
              "#{ligne_tresorerie(entry.reload)}\nRelié à #{MemberAccount.find(d[:cible]).name}, sans nouveau règlement."
            when "sejour" then ventiler_sejour(entry, Stay.find(d[:cible]), d[:montant])
            when "facture_vente"
              facture = SalesInvoice.find(d[:cible])
              lignes = ::Finance::RecordSalesInvoicePayment.new(sales_invoice: facture, cash_entry: entry,
                                                                amount_cents: d[:montant], whodunnit: whodunnit).run!
              facture.reload
              suite = if facture.on_issue?
                        "Imputé sur le 400000 de #{facture.third_party&.name} · #{facture.label} : " \
                          "#{facture.paid? ? facture.status_label.downcase : "reste dû #{euros(facture.remaining_cents)}"}"
                      else
                        "#{lignes.size} ligne(s) de recette ; l'IBAN est mémorisé pour ce client."
                      end
              "#{ligne_tresorerie(entry.reload)}\n#{suite}"
            when "versement_stripe"
              ::Finance::RecordStripePayoutReconciliation.new(stripe_payout: StripePayout.find(d[:cible]), cash_entry: entry,
                                                              whodunnit: whodunnit).run!
              ligne_tresorerie(entry.reload)
            end
          end
        end

        # Le geste « Ventiler » de la file : les lignes viennent du devis du
        # séjour, la base est l'argent reçu, l'IBAN est appris pour ce client.
        def ventiler_sejour(entry, stay, montant)
          lignes = ::Finance::RecordStayVentilation.new(stay: stay, cash_entry: entry, amount_cents: montant,
                                                        whodunnit: whodunnit).run!

          # L'outil écrit dans UNE transaction : le rapprochement du paiement,
          # qui tourne d'habitude au commit, est lancé ici pour que la réponse
          # (et l'aperçu) disent déjà ce qu'il a fait. Il est idempotent.
          ::Stays::SyncBankPayments.new(stay: stay.reload).run!
          paiement = ::Stays::SyncBankPayments.summary(stay: stay.reload, cash_entry: entry)
          "#{ligne_tresorerie(entry.reload)}\nVentilation : " +
            lignes.map { |l| "#{euros(l.amount_cents)} → #{l.general_account&.code}#{" · pôle #{l.team.name}" if l.team} (#{l.label})" }.join(", ") +
            (paiement ? "\n#{paiement}" : "")
        end
      end
    end
  end
end
