module Finance
  # Ce que partagent le grand livre et la balance : une structure (ou toutes),
  # une période, et l'export Excel de ce qui est à l'écran.
  module BooksPeriod
    XLSX = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet".freeze

    extend ActiveSupport::Concern

    private

    def load_books_period
      @entities = LegalEntity.ordered
      @entity = LegalEntity.find_by(id: params[:legal_entity_id]) || only_entity
      @from = parsed_date(params[:from]) || Date.current.beginning_of_year
      @to = parsed_date(params[:to]) || Date.current.end_of_year
    end

    def books_exportable? = @entity.present? && Accounting::BooksWorkbook.exportable?(@entity, @from, @to)

    # À cheval sur deux exercices, l'à-nouveau du second s'ajoute au solde des
    # comptes de bilan, qu'il ne fait que répéter.
    def books_straddle? = @from <= @to && Array(@entity || @entities).any? { |entity| !Accounting::BooksWorkbook.exportable?(entity, @from, @to) }

    # Les filtres de l'écran, à remettre dans un lien.
    def books_params(**changes)
      { legal_entity_id: @entity&.id, from: @from.iso8601, to: @to.iso8601,
        general_account_id: params[:general_account_id].presence, third_party_id: params[:third_party_id].presence }
        .merge(changes).compact
    end

    # Les filtres de l'écran, puis ce qui s'exporte : les boutons, ou ce qui
    # empêche d'exporter. Sans structure, ou à cheval sur deux exercices, le
    # fichier additionnerait ce qui ne s'additionne pas : on dit quoi changer au
    # lieu de proposer le bouton. `exports` : des paires [libellé, adresse].
    def books_props(exports)
      {
        guide: guide_props,
        entities: entity_segments,
        period: { from: @from.iso8601, to: @to.iso8601, from_label: long_date(@from), to_label: long_date(@to) },
        export: {
          state: books_exportable? ? "ready" : (books_straddle? ? "straddle" : "no_entity"),
          entity_name: @entity&.name,
          links: books_exportable? ? exports.map { |label, href| { label: label, href: href } } : []
        }
      }
    end

    def redirect_unexportable(path)
      redirect_to path, alert: @entity ? "L'export tient dans un seul exercice : resserre la période." : "Choisis une structure avant d'exporter."
    end

    def send_workbook(content, filename) = send_data(content, type: XLSX, filename: filename)

    def parsed_date(raw)
      raw.present? ? Date.parse(raw) : nil
    rescue Date::Error
      nil
    end
  end
end
