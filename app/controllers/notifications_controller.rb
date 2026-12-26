# Le centre de notifications (epic #242, phase 2).
#
# `show` est le point d'entrée de TOUS les liens — la colonne du tableau de bord,
# la page, l'email : il marque la notification lue, puis redirige vers l'objet.
# Une seule mécanique « lu + atterrissage », jamais recopiée ailleurs.
#
# Un utilisateur ne voit QUE ses notifications : toutes les lectures partent de
# `current_user.notifications`, jamais de `Notification.find`.
class NotificationsController < InertiaController
  access_section :everyone
  PER_PAGE = 30

  def index
    notifications = scope.newest_first.paginate(page: params[:page], per_page: PER_PAGE)

    render inertia: {
      notifications: notifications.map { |notification| notification_props(notification) },
      unread: scope.unread.count,
      by_email: current_user.notify_by_email?,
      page: notifications.current_page,
      pages: notifications.total_pages,
      total: notifications.total_entries,
      per_page: PER_PAGE
    }
  end

  def show
    notification = scope.find(params[:id])
    notification.mark_read!

    redirect_to safe_target(notification), allow_other_host: false
  end

  def read_all
    scope.unread.update_all(read_at: Time.current)

    redirect_back fallback_location: notifications_path, notice: "Tout est marqué comme lu."
  end

  # « Recevoir aussi par email » — la seule préférence de cet epic.
  def preferences
    current_user.update(notify_by_email: ActiveModel::Type::Boolean.new.cast(params.dig(:user, :notify_by_email)))

    redirect_to notifications_path, notice: preferences_notice
  end

  private

  def scope = current_user.notifications

  def notification_props(notification)
    at = notification.created_at
    {
      id: notification.id,
      title: notification.title,
      body: notification.body.presence,
      at: "#{l(at.to_date, format: "%-d %B %Y")} à #{ShortHour.call(at.strftime("%H:%M"))}",
      read: notification.read?,
      href: notification_path(notification)
    }
  end

  # L'`url` d'une notification est posée par l'application elle-même, mais elle
  # est stockée : on ne renvoie donc jamais ailleurs que chez nous. Un chemin
  # qui ne commence pas par « / » retombe sur l'accueil.
  def safe_target(notification)
    url = notification.url.to_s
    url.start_with?("/") && !url.start_with?("//") ? url : root_path
  end

  def preferences_notice
    if current_user.notify_by_email?
      "Tu recevras aussi tes notifications par email."
    else
      "Tes notifications resteront dans Claudy, sans email."
    end
  end
end
