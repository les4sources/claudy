module Accounting
  # Le PV annuel qui approuve les comptes, écrit par Claudy (Michael,
  # 2026-12-30, séance avec Gaëlle) : `Meeting` = la réunion décrite au
  # formulaire, `Document` = le texte en Markdown, `Prepare` = le document posé
  # dans Documents › Gouvernance › PV annuels.
  #
  # Ici, ce qui change d'une forme juridique à l'autre. Sources : Code des
  # sociétés et des associations (CSA), articles 3:1, 3:10, 5:83, 5:93, 5:98 et
  # 5:153 pour la SRL, 3:51, 11:8 et 11:9 pour la fondation, 4:12 pour la
  # société simple ; statuts de la Fondation publiés au Moniteur belge
  # (convocation écrite quinze jours avant, PV signé par la majorité des
  # administrateurs présents, registre spécial).
  #
  # Une fondation n'a ni membres ni assemblée : ses administrateurs approuvent
  # eux-mêmes les comptes.
  module AnnualMinutes
    Rules = Data.define(:form_label, :of_meeting, :members, :member_label, :notice_days, :shares, :remembers_people, :signature)

    RULES = {
      "foundation" => Rules.new(
        form_label: "Fondation privée", of_meeting: "de la réunion des administrateurs",
        members: "administrateurs", member_label: "Administrateur·rice", notice_days: 15, shares: false, remembers_people: true,
        signature: "Signé par la majorité, au moins, des administrateurs présents, puis conservé au registre spécial avec les procurations."
      ),
      "srl" => Rules.new(
        form_label: "Société à responsabilité limitée", of_meeting: "de l'assemblée générale ordinaire",
        members: "actionnaires", member_label: "Actionnaire", notice_days: 15, shares: true, remembers_people: true,
        signature: "Signé par les membres du bureau et par les actionnaires qui le demandent (article 5:93 du CSA)."
      ),
      # Ses associés ne sont pas publics : Claudy ne retient pas leurs noms.
      "simple_company" => Rules.new(
        form_label: "Société simple", of_meeting: "de l'assemblée des associés",
        members: "associés", member_label: "Associé·e", notice_days: nil, shares: false, remembers_people: false,
        signature: "Signé par les associés présents ou représentés."
      )
    }.freeze

    def self.rules(entity) = RULES.fetch(entity.form)

    # Six mois après la clôture (articles 3:1 et 3:51 du CSA).
    def self.deadline(fiscal_year) = (fiscal_year.ends_on + 1).advance(months: 6) - 1
  end
end
