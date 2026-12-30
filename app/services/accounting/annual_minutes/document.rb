module Accounting
  module AnnualMinutes
    # Le texte du PV, en Markdown, dans l'ordre des PV des années passées.
    #
    # Claudy écrit ce qu'il sait (les chiffres, l'affectation, le budget, les
    # présences annoncées) et laisse « à compléter » tout ce qui se décide ou se
    # constate en séance : un vote, un conflit d'intérêts ou une heure de fin
    # inventés feraient un faux.
    class Document
      BLANK = "à compléter".freeze
      DISCHARGED = { "foundation" => "aux administrateurs", "srl" => "à l'organe d'administration", "simple_company" => "à la gérance" }.freeze

      # Les intitulés trop longs du schéma, pour que les montants gardent leur
      # largeur ; « (−) » : ce qui se retranche du résultat.
      SHORT_LABELS = { depreciation: "Amortissements et réductions de valeur", write_downs: "Réductions de valeur sur stocks et créances",
                       provisions: "Provisions" }.freeze

      def initialize(meeting, today: Date.current)
        @meeting = meeting
        @year = meeting.fiscal_year
        @entity = @year.legal_entity
        @rules = AnnualMinutes.rules(@entity)
        @accounts = AnnualAccounts.new(@year)
        @today = today
      end

      def to_markdown
        body = sections.each_with_index.map { |(title, content), index| "## #{index + 1}. #{title}\n\n#{content.compact.join("\n\n")}" }
        [heading, draft_notice, *body, signatures].join("\n\n") << "\n"
      end

      private

      attr_reader :meeting, :accounts

      def foundation? = @entity.form == "foundation"
      def srl? = @entity.form == "srl"

      def heading
        [
          "# Procès-verbal #{@rules.of_meeting} du #{day(meeting.held_on)}",
          "**Approbation des comptes annuels de l'exercice #{@year.label}, du #{day(@year.starts_on)} au #{day(@year.ends_on)}**",
          ["- Dénomination : #{safe(@entity.name)}", "- Forme juridique : #{@rules.form_label}", "- Siège : #{given(meeting.seat)}",
           "- Numéro d'entreprise : #{given(meeting.company_number)}"].join("\n")
        ].join("\n\n")
      end

      def draft_notice
        lines = ["**Projet préparé par Claudy le #{day(@today)}.** Complète les passages « à compléter », puis retire cet encadré avant la signature."]
        lines += ["Points à régler dans les comptes :", accounts.warnings.map { |warning| "- #{safe(warning)}" }.join("\n")] if accounts.warnings.any?
        lines.join("\n\n").gsub(/^/, "> ").gsub(/^> $/, ">")
      end

      def sections
        [
          ["Ouverture de la séance", opening],
          ["Présences", attendance],
          ["Ordre du jour", [agenda]],
          ["Activité de l'exercice", [blank("chiffres clés et faits marquants de l'année")]],
          ["Présentation des comptes annuels", figures],
          (["Conflits d'intérêts", conflicts] if foundation?),
          ["Approbation des comptes et affectation du résultat", approval],
          ["Décharge", discharge],
          (["Budget #{next_year}", budget] if foundation?),
          (["Actif net négatif", negative_equity] if srl? && equity_cents.negative?),
          ["Situation et perspectives", [blank("situation de l'année en cours, trésorerie, projets")]],
          ["Composition et formalités", formalities],
          ["Divers", [blank("autres points, ou « Néant »")]],
          ["Clôture de la séance", ["L'ordre du jour étant épuisé, la séance est levée à #{blank('heure')}."]]
        ].compact
      end

      # --- La séance -----------------------------------------------------------

      def opening
        [
          "La séance est ouverte le #{day(meeting.held_on)} à #{given(meeting.started_at, 'heure')}, #{given(meeting.place, 'lieu')}.",
          "La présidence est assurée par #{given(meeting.chair, 'nom')} et le secrétariat par #{given(meeting.secretary, 'nom')}.",
          convocation
        ]
      end

      def convocation
        return "Convocation : #{blank("date de l'envoi écrit, avec l'ordre du jour")}." if meeting.convened_on.nil?

        days = meeting.notice_days
        text = "Les #{@rules.members} ont été convoqués par écrit, avec l'ordre du jour, le #{day(meeting.convened_on)}, soit #{days} jour#{'s' if days > 1} avant la séance."
        return text if @rules.notice_days.nil? || days >= @rules.notice_days

        "#{text} Ce délai est inférieur aux #{@rules.notice_days} jours prévus : #{blank('tous présents ou représentés et d’accord de délibérer, ou motif de l’urgence')}."
      end

      def attendance
        headers = [@rules.member_label, "Présence", "Représentation"]
        headers << "Actions" if @rules.shares
        rows = meeting.people.map do |person|
          row = [safe(person.name), person.known? ? person.attendance_label : blank, person.represented_by ? "par #{safe(person.represented_by)}" : ""]
          row << (person.shares&.to_s || blank) if @rules.shares
          row
        end
        [table(headers, rows, right: @rules.shares ? [3] : []), counted, "Constitution de la séance : #{blank('la séance peut valablement délibérer, ou non')}."]
      end

      def counted
        return unless meeting.people.all?(&:known?)

        total = meeting.people.size
        here, sent = %w[present represented].map { |kind| meeting.people.count { |person| person.attendance == kind } }
        excused = total - here - sent
        text = "Présents : #{here}. Représentés : #{sent}. Excusés : #{excused}. Total : #{total}."
        return text unless @rules.shares && meeting.people.all?(&:shares)

        "#{text} Actions présentes ou représentées : #{meeting.people.select(&:counted?).sum(&:shares)} sur #{meeting.people.sum(&:shares)}."
      end

      def agenda
        points = ["Activité de l'exercice #{@year.label}", "Présentation des comptes annuels au #{day(@year.ends_on)}"]
        points << "Conflits d'intérêts éventuels" if foundation?
        points += ["Approbation des comptes et affectation du résultat", "Décharge"]
        points << "Budget #{next_year}" if foundation?
        points << "Actif net négatif : mesures à prendre" if srl? && equity_cents.negative?
        points += ["Situation et perspectives", "Composition et formalités", "Divers"]
        points.each_with_index.map { |point, index| "#{index + 1}. #{point}" }.join("\n")
      end

      # --- Les comptes ---------------------------------------------------------

      def figures
        [
          "Les comptes annuels sont présentés selon le #{accounts.schema_label.downcase_first}, en euros.",
          "### Bilan au #{day(@year.ends_on)}",
          statement("Actif", accounts.assets, "Total de l'actif", accounts.total_assets_cents, accounts.previous_total_assets_cents),
          statement("Passif", accounts.liabilities, "Total du passif", accounts.total_liabilities_cents, accounts.previous_total_liabilities_cents),
          "### Compte de résultats",
          statement("Produits et charges", accounts.income_statement)
        ]
      end

      # Les grandes rubriques et leur premier détail : le reste est aux comptes
      # annexés.
      def statement(title, rows, total = nil, cents = nil, previous = nil)
        kept = rows.reject { |row| row.section? || row.level > 1 || (row.blank? && row.key != :result) }
        lines = kept.map do |row|
          strong = row.level.zero? && row.total?
          [strong ? "**#{label(row)}**" : label(row), *[row.amount_cents, row.previous_cents].map { |value| amount(value, strong: strong) }]
        end
        lines << ["**#{total}**", amount(cents, strong: true), amount(previous, strong: true)] if total
        table([title, @year.label, accounts.previous_year&.label || "Avant"], lines, right: [1, 2])
      end

      def label(row)
        charge = AnnualAccounts::CHARGE_KEYS.include?(row.key) || row.code == "65/66B"
        [safe(SHORT_LABELS.fetch(row.key, row.label)), ("(−)" if charge)].compact.join(" ")
      end

      def approval
        result, before, after = accounts.appropriation.map(&:amount_cents)
        [
          "Les comptes annuels de l'exercice #{@year.label} se clôturent par #{result_words(result)} et un total du bilan de #{known(accounts.total_assets_cents)}.",
          ("Rapport de gestion : #{blank("présenté et approuvé, ou à joindre")}." if foundation?),
          "**Décision sur les comptes :** #{blank(vote_hint)}.",
          "Affectation proposée :",
          table(["Affectation du résultat", "Montant"],
                [["Résultat de l'exercice à affecter", euros(result)], ["Résultat reporté de l'exercice précédent", known(before)],
                 ["**Résultat à reporter**", "**#{known(after)}**"]], right: [1]),
          "**Décision sur l'affectation :** #{blank(vote_hint)}."
        ]
      end

      def vote_hint
        foundation? ? "approuvé par consentement ou par vote, objections éventuelles" : "adopté ou non, voix pour, contre et abstentions"
      end

      def discharge
        ["Un vote distinct, après l'approbation des comptes, porte sur la décharge à donner #{DISCHARGED.fetch(@entity.form)} pour l'exercice #{@year.label}.",
         "**Décision sur la décharge :** #{blank(vote_hint)}."]
      end

      def conflicts
        ["Avant toute décision, la présidence demande si un administrateur a un intérêt patrimonial opposé à celui de la fondation (articles 11:8 et 11:9 du CSA).",
         blank("« Aucun », ou la déclaration de l'administrateur, la nature de la décision, ses conséquences patrimoniales et sa justification")]
      end

      # Une fondation arrête en même temps le budget de l'année qui suit
      # (article 3:51 du CSA). Un budget jamais enregistré n'est qu'une
      # proposition de Claudy : il n'entre pas dans un PV.
      def budget
        sheet = Finance::BudgetSheet.new(legal_entity: @entity, year: next_year)
        intro = "Le budget de l'exercice #{next_year} est soumis en même temps que les comptes (article 3:51 du CSA)."
        return [intro, "Budget : #{blank("aucun budget #{next_year} n'est enregistré dans Claudy")}."] if sheet.draft?

        totals = sheet.budget
        [intro,
         table(["Budget #{next_year}", "Montant"],
               [["Produits", euros(totals.revenue_cents)], ["Charges", euros(totals.expense_cents)], ["**Résultat prévu**", "**#{euros(totals.net_cents)}**"]], right: [1]),
         "**Décision sur le budget :** #{blank(vote_hint)}."]
      end

      def negative_equity
        ["Les capitaux propres au #{day(@year.ends_on)} sont de #{euros(equity_cents)}. Quand l'actif net est négatif, l'article 5:153 du CSA demande une assemblée dans les deux mois, " \
         "sur un rapport spécial de l'organe d'administration, pour décider de la dissolution ou des mesures de redressement.",
         blank("rapport spécial, mesures proposées et décision, à voir avec la comptable")]
      end

      def equity_cents = accounts.liabilities.find { |row| row.code == "10/15" }.amount_cents.to_i

      # --- La suite ------------------------------------------------------------

      def formalities
        [(foundation? || srl? ? "Mandats : #{blank('nominations, démissions et renouvellements, ou « Aucun changement »')}." : nil), filing]
      end

      def filing
        within = day(meeting.held_on + 30)
        if foundation?
          "Dépôt des comptes : à la Banque nationale, dans les trente jours de l'approbation (au plus tard le #{within}), si la fondation dépasse plus d'un des critères de l'article 3:51 du CSA ; " \
            "sinon au dossier tenu par le greffe du tribunal de l'entreprise. #{blank('lieu du dépôt et personne qui s’en charge')}."
        elsif srl?
          last = day([meeting.held_on + 30, (@year.ends_on + 1).advance(months: 7) - 1].min)
          "Dépôt des comptes à la Banque nationale : dans les trente jours de l'approbation et au plus tard sept mois après la clôture, donc pour le #{last}. #{blank('personne qui s’en charge')}."
        else
          "Conservation des comptes approuvés et du présent procès-verbal : #{blank('lieu et personne qui s’en charge')}."
        end
      end

      def signatures
        names = meeting.people.reject { |person| person.attendance == "excused" }.map { |person| [safe(person.name), ""] }
        ["Fait à #{blank('lieu')}, le #{blank('date')}.", @rules.signature, table(["Nom", "Signature"], names)].join("\n\n")
      end

      # --- L'écriture ----------------------------------------------------------

      def next_year = @year.ends_on.year + 1

      def result_words(cents)
        return "un résultat nul" if cents.zero?

        cents.negative? ? "une perte de #{euros(-cents)}" : "un bénéfice de #{euros(cents)}"
      end

      def table(headers, rows, right: [])
        rule = headers.each_index.map { |index| right.include?(index) ? "---:" : "---" }
        [headers, rule, *rows].map { |cells| "| #{cells.join(' | ')} |" }.join("\n")
      end

      def amount(cents, strong: false)
        return "" if cents.nil?

        strong ? "**#{euros(cents)}**" : euros(cents)
      end

      # Le bilan approuvé d'une année reprise peut manquer (`ApprovedStatement`) :
      # il ne vaut pas zéro.
      def known(cents) = cents.nil? ? blank("bilan approuvé, pas enregistré dans Claudy") : euros(cents)

      def euros(cents)
        ActiveSupport::NumberHelper.number_to_currency(cents.to_i / 100.0, unit: "€", format: "%n\u00a0%u", negative_format: "−%n\u00a0%u",
                                                                           separator: ",", delimiter: "\u00a0", precision: 2)
      end

      def day(date) = I18n.l(date, format: "%-d %B %Y")

      def blank(what = nil) = "**[#{[BLANK, what].compact.join(' : ')}]**"

      def given(value, what = nil) = value.present? ? safe(value) : blank(what)

      # Un nom tapé au formulaire ne doit ni casser un tableau ni devenir du
      # Markdown.
      def safe(text) = text.to_s.squish.gsub(/([\\`*_\[\]|<>#~])/) { "\\#{Regexp.last_match(1)}" }
    end
  end
end
