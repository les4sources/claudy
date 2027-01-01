# Ruby 3.4 : ostruct n'est plus chargé d'office (et json 2.21 ne le tire plus
# par effet de bord). Require explicite — seul usage applicatif d'OpenStruct.
require "ostruct"

class ServiceBase
  attr_reader :error
  attr_writer :report_errors, :report_level

  # Les erreurs qui ne peuvent venir que du code : aucune règle métier ne lève
  # un `undefined method … for nil`. Un service ne les tait jamais.
  CODE_ERRORS = [NameError, TypeError, KeyError, ZeroDivisionError, FrozenError, ActiveRecord::StatementInvalid].freeze
  # Deux cas que leur classe range avec les précédentes, mais qu'une saisie
  # suffit à provoquer : un paramètre absent et un doublon refusé par la base.
  INPUT_ERRORS = [ActionController::ParameterMissing, ActiveRecord::RecordNotUnique].freeze

  UNEXPECTED_ERROR_MESSAGE = "Une erreur inattendue s'est produite. Elle a été signalée à l'équipe technique.".freeze

  # Ce qu'on montre à la personne : le message de la règle qui refuse, jamais
  # celui d'un bug, qui ne lui apprend rien.
  def error_message(default: UNEXPECTED_ERROR_MESSAGE)
    return default if error.nil? || code_error?(error)

    error.message
  end

  def set_error_message(message)
    @error = OpenStruct.new
    @error.message = message
  end

  def validation_errors_for(object)
    object.errors.map(&:message).join(", ")
  end

  private

  def catch_error(context: {})
    block_given? ? yield : false
  rescue => e
    Sentry.capture_exception(e) if report_errors? || code_error?(e)
    Rails.logger.public_send(code_error?(e) ? :error : :debug, "#{self.class.name} : #{e.class.name} - #{e.message}")
    Rails.logger.debug { "CONTEXT: #{context}" }
    Rails.logger.debug { Array(e.backtrace).join("\n") }
    @error = e
    false
  end

  def code_error?(error)
    CODE_ERRORS.any? { |type| error.is_a?(type) } && INPUT_ERRORS.none? { |type| error.is_a?(type) }
  end

  def report_errors?
    !!@report_errors
  end

  def report_level
    @report_level || "error"
  end
end

# Erreur métier levée par un service quand une règle refuse l'opération. Le
# message est destiné à l'utilisateur.
class ServiceError < StandardError; end
