class TaskDecorator < ApplicationDecorator
    delegate_all

    decorates_association :human

    def due_date
      l(object.due_date, format: :short) rescue "-"
    end
end
  