# Ce que partagent les écrans React de la Comptabilité : la barre des files,
# l'aide de l'écran que la page rend elle-même sous son en-tête, et les dates
# en toutes lettres. À inclure dans un contrôleur qui hérite
# d'`InertiaController`.
module AccountingReactScreen
  extend ActiveSupport::Concern

  included do
    access_section :accounting
    before_action :set_accounting_shell
  end

  private

  def set_accounting_shell
    @accounting_view = true
    @page_guide_inline = true
  end

  def guide_props
    page = Finance::Guide.page(controller_path, action_name)
    return nil unless page

    { purpose: page.purpose, steps: page.steps,
      terms: page.terms.map { |key| Finance::Guide.term(key) }.compact.map { |t| { word: t.word, definition: t.definition } } }
  end

  def long_date(date) = I18n.l(date, format: "%-d %B %Y")
end
