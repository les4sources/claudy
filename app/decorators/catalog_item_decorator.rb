# Formatage d'affichage d'un article du catalogue (issue #157).
class CatalogItemDecorator < ApplicationDecorator
  delegate_all

  def member_price(on: Date.current)
    format_cents(price_on(on)&.member_price_cents)
  end

  def public_price(on: Date.current)
    format_cents(price_on(on)&.public_price_cents)
  end

  def unit_suffix = "/ #{object.unit_label}"

  private

  def format_cents(cents)
    cents.nil? ? "—" : h.number_to_currency(cents / 100.0)
  end
end
