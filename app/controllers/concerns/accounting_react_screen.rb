# Ce que partagent les écrans React de la Comptabilité : la barre des files,
# l'aide de l'écran que la page rend elle-même sous son en-tête, le filtre
# « Structure » et les erreurs d'un formulaire. À inclure dans un contrôleur qui
# hérite d'`InertiaController`.
module AccountingReactScreen
  extend ActiveSupport::Concern
  include PageGuideProps

  included do
    access_section :accounting
    before_action :set_accounting_shell
  end

  private

  def set_accounting_shell
    @accounting_view = true
    @page_guide_inline = true
  end

  def long_date(date) = I18n.l(date, format: "%-d %B %Y")

  # Ce qu'on ouvre derrière un montant : voir `Bookkeeping::Details`.
  def amount_detail(kind, **params) = Bookkeeping::Details.path(helpers, kind, **params)

  # Les erreurs d'un modèle, un message par champ.
  def form_errors(record) = record.errors.to_hash.transform_values(&:first)

  # Le filtre « Structure » en haut d'un écran (Michael, 2026-10-30) : les
  # structures actives et celle choisie, nil = toutes.
  def load_entity_filter(param = :legal_entity_id)
    @entities = LegalEntity.actives.ordered.to_a
    @entity = @entities.find { |entity| entity.id == params[param].to_i } || only_entity
  end

  # Qui ne lit qu'une structure n'a pas à la choisir : elle est toujours posée.
  def only_entity = (@entities.first if entity_reader?)

  # Ses modes d'emploi décrivent des gestes qu'une lecture seule n'a pas.
  def guide_props = entity_reader? ? nil : super

  # Ses pastilles (`Segmented`) : « Toutes », puis une par structure. Des liens
  # qui gardent les autres filtres de l'adresse.
  # - `all` : false quand l'écran exige une structure ;
  # - `drop` : ce qu'on oublie en changeant de structure (l'exercice…).
  def entity_segments(param: :legal_entity_id, all: true, drop: [])
    return [] if entity_reader?

    kept = request.query_parameters.except(param.to_s, "page", *drop.map(&:to_s))
    href = ->(id) { [request.path, (id ? kept.merge(param.to_s => id) : kept).to_query.presence].compact.join("?") }
    segments = @entities.map { |entity| { label: entity.name, href: href.call(entity.id), current: entity == @entity } }
    all ? [{ label: "Toutes", href: href.call(nil), current: @entity.nil? }, *segments] : segments
  end
end
