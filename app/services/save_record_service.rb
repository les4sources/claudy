# Enregistrer ce qu'un formulaire envoie, pour une fiche neuve comme pour une
# fiche existante : les deux acceptent les mêmes champs et suivent les mêmes
# règles, écrits une seule fois.
#
#   module Spaces
#     class SaveService < SaveRecordService
#       saves :space, :name, :capacity
#     end
#   end
#
#   Spaces::SaveService.new.run(params)                # crée
#   Spaces::SaveService.new(space: @space).run(params) # modifie
#
# Une règle propre à la fiche va dans `before_save` ou `after_save` ; tout se
# passe dans une transaction, un refus n'enregistre donc rien à moitié.
class SaveRecordService < ServiceBase
  class << self
    attr_reader :record_name, :permitted

    def saves(record_name, *permitted)
      @record_name = record_name
      @permitted = permitted
      define_method(record_name) { @record }
    end
  end

  def initialize(**given)
    @record = given[self.class.record_name] || build_record
    @report_errors = true
  end

  def run(params = {})
    catch_error(context: { params: params }) { run!(params) }
  end

  def run!(params = {})
    submitted = params.require(self.class.record_name)
    @record.transaction do
      @record.attributes = submitted.permit(*permitted)
      before_save(submitted)
      @record.save!
      after_save(submitted)
    end
    true
  end

  private

  def build_record = self.class.record_name.to_s.classify.constantize.new

  def permitted = self.class.permitted

  def before_save(submitted); end

  def after_save(submitted); end
end
