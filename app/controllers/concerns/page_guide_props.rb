# L'aide d'un écran (`Finance::Guide`), pour `components/finance/PageGuide`.
module PageGuideProps
  private

  def guide_props
    page = Finance::Guide.page(controller_path, action_name)
    return nil unless page

    { purpose: page.purpose, steps: page.steps,
      terms: page.terms.map { |key| Finance::Guide.term(key) }.compact.map { |t| { word: t.word, definition: t.definition } } }
  end
end
