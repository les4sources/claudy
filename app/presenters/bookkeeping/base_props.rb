module Bookkeeping
  # Le socle des écrans React de la Comptabilité : ce que chaque présentateur
  # dit de la même façon (une date, une liste de choix). `view` = `helpers`,
  # pour les routes et les formats.
  class BaseProps
    def initialize(view:)
      @view = view
    end

    private

    attr_reader :view

    def long_date(date) = date && I18n.l(date, format: "%-d %B %Y")
    def month_name(date) = I18n.l(date, format: "%B %Y")

    # Le dossier des factures d'avant Claudy (`:purchases`, `:sales`), pour qui
    # ouvre Documents.
    def archive_url(kind)
      return unless view.section_readable?(:documents)

      folder = Documents::InvoiceArchive.folder(kind)
      folder && view.documents_folder_path(folder)
    end

    # Ce qu'on ouvre derrière un montant : voir `Details`.
    def detail(kind, **params) = Details.path(view, kind, **params)
    def parts(...) = Details.parts(...)
    def part(...) = Details.part(...)

    # Un champ texte n'accepte pas `nil` : les valeurs d'un formulaire partent
    # en chaînes, une date au format ISO.
    def field(value) = value.respond_to?(:iso8601) ? value.iso8601 : value.to_s

    # `{ "debt" => "Dette" }` en choix de liste.
    def choices(labels) = labels.map { |value, label| { value: value, label: label } }

    def records(scope, label = :name) = scope.map { |record| { value: record.id.to_s, label: record.public_send(label).to_s } }

    # La même liste, avec le choix déjà posé même s'il n'est plus proposé (un
    # compte désactivé depuis) : sinon le champ aurait l'air vide.
    def records_with(current, scope, label = :name) = records(scope.to_a | [current].compact, label)
  end
end
