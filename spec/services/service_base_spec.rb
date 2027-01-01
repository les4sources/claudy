require "rails_helper"

RSpec.describe ServiceBase do
  # Un service minimal, qui rate comme on le lui demande.
  def service(report: false, &failure)
    Class.new(described_class) do
      define_method(:initialize) { @report_errors = report }
      define_method(:run) { catch_error { failure.call } }
    end.new
  end

  before { allow(Sentry).to receive(:capture_exception) }

  it "signale toujours une erreur de code, et n'en montre pas le message" do
    failing = service { nil.total_cents }

    expect(failing.run).to be(false)
    expect(Sentry).to have_received(:capture_exception).with(an_instance_of(NoMethodError))
    expect(failing.error_message).to eq(ServiceBase::UNEXPECTED_ERROR_MESSAGE)
  end

  it "garde le message d'une règle métier, sans la signaler" do
    failing = service { raise ServiceError, "Ce mois est arrêté." }

    expect(failing.run).to be(false)
    expect(Sentry).not_to have_received(:capture_exception)
    expect(failing.error_message).to eq("Ce mois est arrêté.")
  end

  it "ne prend pas un paramètre absent pour un bug" do
    failing = service { raise ActionController::ParameterMissing.new(:decision) }

    failing.run

    expect(Sentry).not_to have_received(:capture_exception)
  end

  it "signale aussi les refus quand le service le demande" do
    service(report: true) { raise ServiceError, "Non." }.run

    expect(Sentry).to have_received(:capture_exception)
  end
end
