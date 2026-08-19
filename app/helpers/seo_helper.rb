module SeoHelper
  SITE_NAME = "MagicShire"
  DEFAULT_TITLE = "MagicShire — Used magic effects marketplace"
  DEFAULT_DESCRIPTION = "A cozy marketplace to buy and sell used magic effects. Sellers keep 100% — buyers pay you directly."
  DEFAULT_IMAGE_PATH = "/images/shire-landscape.jpg"

  NOINDEX_PREFIXES = %w[
    /admin /session /registration /passwords /profile /my_listings
    /notifications /conversations /offers /purchases /sold
    /wishlist_items /saved_searches /support
  ].freeze

  def seo(title: nil, description: nil, canonical: nil, image: nil, type: nil, robots: nil, noindex: false)
    content_for(:title, title) if title.present?
    content_for(:meta_description, description) if description.present?
    content_for(:canonical_url, canonical) if canonical.present?
    content_for(:og_image, image) if image.present?
    content_for(:og_type, type) if type.present?
    content_for(:robots, robots) if robots.present?
    content_for(:robots, "noindex, nofollow") if noindex
  end

  def seo_document_title
    content_for?(:title) ? content_for(:title) : DEFAULT_TITLE
  end

  def seo_document_description
    raw = content_for?(:meta_description) ? content_for(:meta_description) : DEFAULT_DESCRIPTION
    strip_tags(raw.to_s).squish.truncate(160)
  end

  def seo_canonical_url
    content_for?(:canonical_url) ? content_for(:canonical_url) : request.original_url.split("?", 2).first
  end

  def seo_robots_content
    return content_for(:robots) if content_for?(:robots)
    return "noindex, nofollow" if seo_noindex_path?

    "index, follow"
  end

  def seo_og_type
    content_for?(:og_type) ? content_for(:og_type) : "website"
  end

  def seo_image_url
    return content_for(:og_image) if content_for?(:og_image)

    "#{request.base_url}#{DEFAULT_IMAGE_PATH}"
  end

  def listing_json_ld(listing)
    images = listing.ordered_photo_attachments.filter_map { |photo| url_for(photo) }
    {
      "@context" => "https://schema.org",
      "@type" => "Product",
      "name" => listing.display_title,
      "description" => listing.seo_description,
      "url" => listing_url(listing),
      "image" => images.presence,
      "brand" => { "@type" => "Brand", "name" => SITE_NAME },
      "offers" => {
        "@type" => "Offer",
        "url" => listing_url(listing),
        "priceCurrency" => listing.currency.presence || "USD",
        "price" => format("%.2f", listing.price_dollars.to_f),
        "availability" => "https://schema.org/InStock",
        "itemCondition" => "https://schema.org/UsedCondition",
        "seller" => { "@type" => "Person", "name" => listing.user.display_name }
      }.compact
    }.compact
  end

  def seo_noindex_path?
    path = request.path
    return true if path.end_with?("/new") || path.end_with?("/edit")
    return true if params[:preview].present?

    NOINDEX_PREFIXES.any? { |prefix| path == prefix || path.start_with?("#{prefix}/") }
  end
end
