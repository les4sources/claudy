# Erreur métier levée par un service quand une règle refuse l'opération. Le
# message est destiné à l'utilisateur.
#
# Dans son propre fichier : rangée dans `service_base.rb`, elle restait inconnue
# tant qu'aucun service n'avait été chargé, et un refus devenait une erreur 500.
class ServiceError < StandardError; end
