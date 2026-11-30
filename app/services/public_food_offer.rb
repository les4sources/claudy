# Repas, pain et épicerie face au grand public (Michael, 2026-11-30).
#
# On suspend un temps toute communication publique sur la petite restauration,
# le pain de Tranches de Vie et l'épicerie : le funnel /reservation ne propose
# plus le besoin « Repas » ni le bloc « Repas & pain », et l'email de
# confirmation ne renvoie plus vers Tranches de Vie. Les pages séjour du client
# (/sejour/:token, privées) et l'admin ne changent pas.
#
# Masqué par défaut : aucune ligne `Setting` = masqué. On le réaffiche depuis
# Cuisine › Réglages (case « Montrer au grand public »), sans redéploiement.
# Toute lecture passe par ici, jamais par la clé à la main.
module PublicFoodOffer
  KEY = "public.food_offer.visible".freeze

  module_function

  def visible? = Setting[KEY] == "1"

  def hidden? = !visible?

  def set_visible(visible)
    Setting.set(KEY, visible ? "1" : "0")
  end
end
