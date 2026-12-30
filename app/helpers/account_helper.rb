# Les écrans de compte (connexion, mots de passe, inscription) restent en Slim,
# aux classes du design system v2 : mêmes champs et messages que `Field` et
# `Flash` côté React.
module AccountHelper
  # Les formes des statuts, reprises de `components/ui/glyphs.ts`.
  ACCOUNT_MESSAGE_SHAPES = {
    ok: '<circle cx="6" cy="6" r="5.5" fill="currentColor"/><path d="M3.6 6.2l1.6 1.6 3.2-3.4" fill="none" stroke="#fff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>',
    no: '<rect x="1" y="1" width="10" height="10" rx="2.5" fill="currentColor"/><path d="M4 4l4 4M8 4 4 8" stroke="#fbe6e2" stroke-width="1.5" stroke-linecap="round"/>'
  }.freeze

  # Un message en tête du formulaire : forme + mots, jamais la couleur seule.
  def account_message(kind, content)
    icon = tag.svg(ACCOUNT_MESSAGE_SHAPES.fetch(kind).html_safe, class: "ui-flash-ico", viewBox: "0 0 12 12", "aria-hidden": true)
    tag.div(safe_join([icon, tag.div(content)]),
            class: "ui-flash ui-flash-#{kind}",
            role: kind == :no ? "alert" : "status",
            data: { turbo_cache: false })
  end

  # Libellé, champ, aide : le même trio que `TextField`.
  def account_field(form, name, label, type: :password_field, hint: nil, **input)
    hint_id = "#{form.field_id(name)}-help" if hint
    tag.div(class: "ui-field") do
      safe_join([
        form.label(name, label, class: "ui-label"),
        form.public_send(type, name, class: "ui-input", "aria-describedby": hint_id, **input),
        (tag.p(hint, id: hint_id, class: "ui-hint") if hint)
      ].compact)
    end
  end
end
