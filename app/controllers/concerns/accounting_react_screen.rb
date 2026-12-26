# Ce que partagent les écrans React de la Comptabilité : la barre des files,
# l'aide de l'écran que la page rend elle-même sous son en-tête, et les dates
# en toutes lettres. À inclure dans un contrôleur qui hérite
# d'`InertiaController`.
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
end
