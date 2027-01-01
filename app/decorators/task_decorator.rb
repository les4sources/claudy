class TaskDecorator < ApplicationDecorator
    delegate_all

    decorates_association :human

    def due_date
      object.due_date ? l(object.due_date, format: :short) : "-"
    end
end
  