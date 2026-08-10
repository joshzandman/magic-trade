module AdminHelper
  def admin_money(cents)
    number_to_currency((cents.to_i) / 100.0, unit: "$", precision: 2)
  end

  def admin_stat_card(label:, value:, hint: nil, accent: false)
    wrapper = accent ? "border-gold-200 bg-gradient-to-br from-gold-50 to-white shadow-sm" : "border-ink-200/80 bg-white"
    tag.div(class: "rounded-2xl border #{wrapper} p-5") do
      safe_join([
        tag.p(label, class: "text-xs font-semibold uppercase tracking-wider text-ink-500"),
        tag.p(value, class: "mt-2 font-display text-2xl font-semibold tracking-tight text-ink-900 sm:text-3xl"),
        (hint.present? ? tag.p(hint, class: "mt-1 text-xs text-ink-500") : nil)
      ].compact)
    end
  end
end
