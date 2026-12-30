require "rails_helper"
require "rake"

RSpec.describe "documents:purge_transit", type: :task do
  before(:all) do
    Rails.application.load_tasks unless Rake::Task.task_defined?("documents:purge_transit")
  end

  def run_task(apply: false)
    task = Rake::Task["documents:purge_transit"]
    task.reenable
    previous_apply = ENV["APPLY"]
    ENV["APPLY"] = apply ? "1" : nil
    original = $stdout
    $stdout = buffer = StringIO.new
    task.invoke
    buffer.string
  ensure
    $stdout = original
    ENV["APPLY"] = previous_apply
  end

  def blob(filename, content_type: "application/octet-stream")
    ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new("contenu"), filename: filename, content_type: content_type, identify: false
    )
  end

  let!(:paquets) { [blob("b0.bin"), blob("b21.bin"), blob("transit-test.bin")] }
  let!(:autres) { [blob("sauvegarde.bin"), blob("b0.bin.pdf"), blob("b3.bin", content_type: "application/pdf")] }

  let!(:document) do
    folder = DocumentFolder.create!(name: "Technique")
    DocumentFile.new(folder: folder, name: "b7.bin").tap do |file|
      file.file.attach(blob("b7.bin"))
      file.save!
    end
  end

  it "ne supprime rien sans APPLY=1" do
    expect { expect(run_task).to include("3 fichier(s)") }.not_to change(ActiveStorage::Blob, :count)
  end

  it "supprime les seuls paquets de transit, jamais un fichier rattaché ou d'un autre nom" do
    run_task(apply: true)

    expect(ActiveStorage::Blob.where(id: paquets.map(&:id))).to be_empty
    expect(ActiveStorage::Blob.where(id: autres.map(&:id)).count).to eq(3)
    expect(document.reload.file).to be_attached
    expect(paquets.first.service.exist?(paquets.first.key)).to be(false)
  end
end
