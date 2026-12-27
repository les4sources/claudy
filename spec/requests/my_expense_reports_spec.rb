require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Mes notes de frais (Michael, 2026-12-09) : chaque membre retrouve les notes
# dont il est le bénéficiaire, leur statut, et corrige celles que la compta n'a
# pas encore traitées. Écrans React.
RSpec.describe "Mes notes de frais", type: :request do
  include Devise::Test::IntegrationHelpers
  include FinanceBuilders

  let(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:fiscal_year) { build_fiscal_year(entity, year: Date.current.year) }
  let!(:supplier_account) { build_general_account(code: "440000", name: "Fournisseurs", klass: 4, nature: "liability") }
  let!(:expense_account) { build_general_account(code: "610000", name: "Services et biens divers", klass: 6, nature: "expense") }
  let(:human) { Human.create!(name: "Sébastien Test", iban: "BE68539007547034") }
  let(:autre) { Human.create!(name: "Aline Test") }
  # Un Sourcier : il saisit ses notes, la Comptabilité lui est fermée.
  let(:user) { User.create!(email: "membre@les4sources.be", password: "password123", access_roles: %w[sourcier], human_id: human.id) }

  before { sign_in user }

  def build_report(person: human, amount_cents: 8_740, kind: "expenses", label: "Visserie")
    report = ExpenseReport.create!(kind: kind, human: person, legal_entity: entity,
                                   status: "recorded", submitted_on: Date.current)
    report.expense_lines.create!(spent_on: Date.current, label: label,
                                 amount_cents: amount_cents, receipt_on_paper: true)
    report.reload
  end

  def process!(report)
    ExpenseReports::Process.new(expense_report: report, accounts: report.expense_lines.to_h { |line| [line.id.to_s, expense_account.id.to_s] }).run!
    report.reload
  end

  describe "la liste" do
    it "montre mes notes, leur statut et ce qui reste à me rembourser, pas celles des autres" do
      mienne = build_report(label: "Visserie")
      traitee = process!(build_report(amount_cents: 2_000, label: "Graines"))
      build_report(person: autre, label: "Achat d'Aline")

      get my_expense_reports_path

      expect(response).to have_http_status(:ok)
      expect_inertia.to render_component("my_expense_reports/index")
      reports = inertia.props[:openReports].index_by { |report| report["id"] }
      expect(reports.keys).to contain_exactly(mienne.id, traitee.id)
      expect(reports[mienne.id]).to include("status" => { "kind" => "wait", "label" => "Enregistrée" }, "totalCents" => 8_740,
                                            "editUrl" => edit_my_expense_report_path(mienne))
      expect(reports[traitee.id]).to include("status" => { "kind" => "pre", "label" => "En traitement" }, "editUrl" => nil)
      expect(inertia.props[:closedReports]).to be_empty
      expect(inertia.props[:newUrls]).to be_present
    end

    it "dit qu'un compte sans membre n'a pas de notes" do
      user.update!(human_id: nil)

      get my_expense_reports_path

      expect(response).to have_http_status(:ok)
      expect(inertia.props).to include(hasMember: false, openReports: [], newUrls: nil)
    end

    it "s'ouvre à un rôle qui ne saisit pas, sans bouton Modifier" do
      kid = User.create!(email: "kid@les4sources.be", password: "password123", access_roles: %w[kid], human_id: human.id)
      note = build_report
      sign_in kid

      get my_expense_reports_path

      expect(response).to have_http_status(:ok)
      expect(inertia.props[:openReports].first).to include("id" => note.id, "editUrl" => nil)
      expect(inertia.props[:newUrls]).to be_nil
    end
  end

  describe "la fiche" do
    it "montre les lignes, le statut et les numéros des tickets papier" do
      note = build_report

      get my_expense_report_path(note)

      expect(response).to have_http_status(:ok)
      expect_inertia.to render_component("my_expense_reports/show")
      report = inertia.props[:report]
      expect(report["lines"].first).to include("label" => "Visserie", "amountCents" => 8_740)
      expect(report["paperTickets"].map { |ticket| ticket["number"] }).to eq(["#{note.id}-1"])
      expect(report["hint"]).to include("tu peux encore la modifier")
      expect(report["iban"]).to be_present
      expect(response.body).not_to include("BE68539007547034")
    end

    it "ne montre pas la note d'un autre" do
      note = build_report(person: autre)

      expect { get my_expense_report_path(note) }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "donne le motif d'un refus" do
      note = build_report
      ExpenseReports::Reject.new(expense_report: note, reason: "Ticket illisible").run!

      get my_expense_report_path(note)

      expect(inertia.props[:report]["status"]["label"]).to eq("Rejetée")
      expect(inertia.props[:report]["hint"]).to include("Ticket illisible")
    end
  end

  describe "la modification" do
    it "corrige une note enregistrée sans en changer le bénéficiaire" do
      note = build_report
      line = note.expense_lines.first

      get edit_my_expense_report_path(note)
      expect(response).to have_http_status(:ok)
      expect(inertia.props[:url]).to eq(my_expense_report_path(note))
      expect(inertia.props[:report]["lines"].first).to include("id" => line.id, "amount" => "87,40", "receiptOnPaper" => true)

      patch my_expense_report_path(note), params: {
        expense_report: {
          human_id: autre.id,
          expense_lines_attributes: { "0" => { id: line.id, label: "Visserie inox", amount_in_euros: "12,50" } }
        }
      }

      expect(response).to redirect_to(my_expense_report_path(note))
      note.reload
      expect(note.human).to eq(human)
      expect(note.expense_lines.first.label).to eq("Visserie inox")
      expect(note.total_cents).to eq(1_250)
    end

    it "dit sur quelle ligne ça coince, et ne garde rien" do
      note = build_report
      line = note.expense_lines.first

      patch my_expense_report_path(note), params: {
        expense_report: {
          expense_lines_attributes: { "0" => { id: line.id, label: "Vis", amount_in_euros: "10,00" },
                                      "1" => { spent_on: Date.current.to_s, label: "Graines", amount_in_euros: "" } }
        }
      }

      expect(response).to redirect_to(edit_my_expense_report_path(note))
      follow_redirect!
      errors = inertia.props[:errors]
      expect(errors.keys.map(&:to_s)).to contain_exactly("lines.1.amount", "lines.1.receipt")
      expect(line.reload.label).to eq("Visserie")
    end

    it "retire une ligne et en ajoute une avec son ticket, comme l'envoie le formulaire" do
      note = build_report
      ticket = Rack::Test::UploadedFile.new(StringIO.new("%PDF-1.4"), "application/pdf", original_filename: "ticket.pdf")

      patch my_expense_report_path(note), params: {
        expense_report: {
          expense_lines_attributes: {
            "0" => { spent_on: Date.current.to_s, label: "Graines", amount_in_euros: "4,20", receipt_on_paper: "0", receipt: ticket },
            "1" => { id: note.expense_lines.first.id, _destroy: "1" }
          }
        }
      }

      expect(response).to redirect_to(my_expense_report_path(note))
      expect(note.reload.expense_lines.map { |line| [line.label, line.amount_cents, line.receipt.attached?] }).to eq([["Graines", 420, true]])
    end

    it "refuse une note déjà traitée" do
      note = process!(build_report)

      get edit_my_expense_report_path(note)
      expect(response).to redirect_to(my_expense_report_path(note))

      patch my_expense_report_path(note), params: { expense_report: { notes: "Oups" } }
      expect(response).to redirect_to(my_expense_report_path(note))
      expect(note.reload.notes).to be_nil
    end

    it "supprime une note enregistrée, pas une note traitée" do
      note = build_report
      traitee = process!(build_report(label: "Graines"))

      expect { delete my_expense_report_path(note) }.to change(ExpenseReport, :count).by(-1)
      expect(response).to redirect_to(my_expense_reports_path)

      expect { delete my_expense_report_path(traitee) }.not_to change(ExpenseReport, :count)
    end

    it "est fermée à un rôle qui ne saisit pas" do
      kid = User.create!(email: "kid@les4sources.be", password: "password123", access_roles: %w[kid], human_id: human.id)
      note = build_report
      sign_in kid

      patch my_expense_report_path(note), params: { expense_report: { notes: "Oups" } }

      expect(note.reload.notes).to be_nil
    end
  end

  describe "les chemins qui y mènent" do
    it "renvoie la fiche de la compta vers la mienne quand je n'ouvre pas la Comptabilité" do
      note = build_report

      get finance_expense_report_path(note)

      expect(response).to redirect_to(my_expense_report_path(note))
    end

    it "garde la fiche de la compta fermée pour la note d'un autre" do
      note = build_report(person: autre)

      get finance_expense_report_path(note)

      expect(response).to have_http_status(:redirect)
      expect(flash[:alert]).to eq(AccessControl::NO_ACCESS)
    end

    it "ouvre ma note juste après l'avoir saisie" do
      post finance_expense_reports_path, params: {
        expense_report: {
          human_id: human.id, legal_entity_id: entity.id, kind: "expenses", submitted_on: Date.current.to_s,
          expense_lines_attributes: { "0" => { spent_on: Date.current.to_s, label: "Visserie",
                                               amount_in_euros: "24,90", receipt_on_paper: "1" } }
        }
      }

      expect(response).to redirect_to(my_expense_report_path(ExpenseReport.last))
    end

    it "montre mes dernières notes sur mon tableau de bord, sans montant" do
      build_report(amount_cents: 4_321)

      get dashboard_path

      expect(response.body).to include("Mes notes de frais").and include(my_expense_reports_path)
      expect(response.body).not_to include("43,21")
    end

    it "ne montre pas les notes d'un autre sur son tableau de bord" do
      build_report(person: autre)

      get dashboard_path(human_id: autre.id)

      expect(response.body).not_to include(my_expense_reports_path + "/")
    end

    it "les annonce dans « Pour toi » et le menu du compte de la nouvelle interface" do
      user.update!(new_interface: true)
      build_report

      get today_path

      expect(inertia.props[:forMe]["items"]).to include(hash_including("title" => "1 note de frais en cours", "href" => my_expense_reports_path))
      expect(shell["account"]["links"].pluck("url")).to include(my_expense_reports_path)
    end
  end

  describe "le fil de la note" do
    it "laisse le bénéficiaire répondre à la compta" do
      note = build_report

      expect {
        post comments_path, params: { comment: { commentable_type: "ExpenseReport", commentable_id: note.id, body: "Le ticket est dans le bac." } },
                            headers: { "Accept" => "text/vnd.turbo-stream.html" }
      }.to change(Comment, :count).by(1)
    end

    it "revient sur la fiche depuis l'écran React, et dit pourquoi un message vide est refusé" do
      note = build_report
      fiche = my_expense_report_url(note)
      send_body = lambda do |body|
        post comments_path, params: { comment: { commentable_type: "ExpenseReport", commentable_id: note.id, body: body } },
                            headers: { "Referer" => fiche }
      end

      send_body.call("<p>Le ticket est dans le bac.</p>")
      expect(response).to redirect_to(fiche)
      expect(flash[:alert]).to be_nil
      follow_redirect!
      message = inertia.props[:thread]["comments"].first
      expect(message).to include("mine" => true, "editable" => true)
      expect(message["html"]).to include("Le ticket est dans le bac.")

      send_body.call("")
      expect(response).to redirect_to(fiche)
      expect(flash[:alert]).to include("ne peut pas être vide")
    end

    it "ne laisse pas commenter la note d'un autre" do
      note = build_report(person: autre)

      post comments_path, params: { comment: { commentable_type: "ExpenseReport", commentable_id: note.id, body: "Coucou" } }

      expect(response).to have_http_status(:forbidden)
    end
  end
end
