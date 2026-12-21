# Catalogue du design system de la nouvelle interface (Michael, 2026-12-21) :
# chaque bloc React de `app/frontend/components/ui`, ses variantes et ses
# états, sur une page à lui (`/design-system/<bloc>`). Michael les passe en
# revue ; les écrans existants ne sont portés en React qu'une fois le
# catalogue validé. Remplace la vitrine `/exemple-react/socle` (lot 0).
#
# Toutes les données montrées sont des exemples écrits dans le frontend
# (components/design_system/fixtures.ts) : rien n'est lu ni enregistré.
# Rails ne fait que renvoyer les paramètres de l'adresse (recherche, filtres,
# page, tri) pour que les démos de filtres marchent pour de vrai, et répondre
# aux deux envois d'essai (formulaire, geste) comme le ferait un vrai écran.
#
# Pas d'`access_section` : réservé aux Sourciers.
class DesignSystemController < InertiaController
  SLUG = /\A[a-z0-9-]{1,40}\z/
  FLASH_KINDS = %w[notice info alert].freeze
  MONTH = /\A20\d\d-(0[1-9]|1[0-2])\z/

  def show
    slug = params[:slug].presence
    raise ActionController::RoutingError, "Bloc inconnu" if slug && !slug.match?(SLUG)

    render inertia: {
      slug: slug,
      query: {
        q: params[:q].to_s.first(80),
        statut: params[:statut].to_s.first(20),
        types: Array(params[:types]).map(&:to_s).first(6),
        page: params[:page].to_i.clamp(1, 99),
        tri: params[:tri].to_s.first(20),
        sens: params[:sens] == "desc" ? "desc" : "asc",
        mois: params[:mois].to_s[MONTH].to_s,
        jour: day_param
      },
      urls: {
        essai: design_system_try_path,
        geste: design_system_gesture_path,
        direct_upload: rails_direct_uploads_url,
        blob_template: rails_service_blob_url(":signed_id", ":filename")
      }
    }
  end

  # Aller-retour d'un formulaire : erreurs de Rails sous les champs (et dans
  # le résumé en tête), message au succès. Rien n'est enregistré.
  def try_form
    attrs = params.fetch(:essai, {}).permit(:label, :amount_cents, :account, :date, :note, :paid)
    errors = {}
    errors["essai.label"] = "Donne un libellé." if attrs[:label].blank?
    if attrs[:amount_cents].blank?
      errors["essai.amount_cents"] = "Donne un montant."
    elsif !attrs[:amount_cents].to_i.positive?
      errors["essai.amount_cents"] = "Le montant doit être plus grand que zéro."
    end
    errors["essai.account"] = "Choisis un compte." if attrs[:account].blank?
    errors["essai.date"] = "Choisis une date." if attrs[:date].blank?

    if errors.any?
      redirect_to design_system_page_path("formulaire"), inertia: { errors: errors }
    else
      redirect_to design_system_page_path("formulaire"),
                  notice: "Essai réussi : « #{attrs[:label]} », #{helpers.number_to_currency(attrs[:amount_cents].to_i / 100.0)}. Rien n’a été enregistré."
    end
  end

  # Un geste d'essai (valider, archiver, supprimer, écrire un message) :
  # Rails répond comme un vrai contrôleur, `redirect_to` vers la page avec un
  # message. `kind` choisit le message (notice, info, alert).
  def gesture
    back = params[:back].to_s.match?(SLUG) ? params[:back].to_s : nil
    kind = FLASH_KINDS.include?(params[:kind]) ? params[:kind] : "notice"
    label = params[:label].to_s.squish.first(80).presence || "Geste"
    message = case kind
              when "alert" then "Refusé : « #{label} ». C’est le message d’un geste qui n’a pas pu se faire."
              when "info" then "Pour info : « #{label} ». Rien n’a été enregistré."
              else "C’est fait : « #{label} ». Rien n’a été enregistré."
              end
    # `flash[...]` et pas `redirect_to …, info:` : seuls notice et alert sont
    # des options de redirect_to (pas d'`add_flash_types`).
    flash[kind] = message
    redirect_to(back ? design_system_page_path(back) : design_system_path)
  end

  private

  # Le jour choisi dans le calendrier, vide s'il n'existe pas (31 février).
  def day_param
    jour = params[:jour].to_s
    jour.match?(/\A20\d\d-\d\d-\d\d\z/) && Date.iso8601(jour) ? jour : ""
  rescue Date::Error
    ""
  end
end
