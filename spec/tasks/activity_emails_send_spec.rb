require "rails_helper"
require "rake"

# Invitation J-30 à réserver ses activités. On n'écrit au client qu'une fois
# que l'équipe s'est engagée (pré-confirmé ou confirmé) : une demande en
# attente n'a pas encore été regardée (Michael 2026-12-16, séjour #651).
RSpec.describe "activity_emails:send", type: :task, queue_adapter: :test do
  include ActiveJob::TestHelper

  before(:all) do
    Rails.application.load_tasks unless Rake::Task.task_defined?("activity_emails:send")
  end

  def run_task
    task = Rake::Task["activity_emails:send"]
    task.reenable
    original = $stdout
    $stdout = StringIO.new
    task.invoke
  ensure
    $stdout = original
  end

  let(:arrival) { Date.today + 30 }

  before do
    experience = Experience.create!(name: "Balade avec les ânes")
    ExperienceAvailability.create!(experience: experience, available_on: arrival, starts_at: "10:00")
  end

  def build_stay(email:, status:)
    customer = Customer.create!(email: email, customer_type: "individual")
    Stay.create!(customer: customer, status: status, total_amount_cents: 40_000,
                 arrival_date: arrival, departure_date: arrival + 2)
  end

  it "invite un séjour confirmé ou pré-confirmé" do
    confirmed = build_stay(email: "ok@example.com", status: "confirmed")
    pre = build_stay(email: "pre@example.com", status: "pre_confirmed")

    expect { run_task }
      .to have_enqueued_mail(ActivitySelectionMailer, :invitation).exactly(2).times

    expect(confirmed.reload.activity_email_sent_at).to be_present
    expect(pre.reload.activity_email_sent_at).to be_present
  end

  it "n'écrit pas à une demande en attente" do
    stay = build_stay(email: "pending@example.com", status: "pending")

    expect { run_task }.not_to have_enqueued_mail(ActivitySelectionMailer, :invitation)
    expect(stay.reload.activity_email_sent_at).to be_nil
  end
end
