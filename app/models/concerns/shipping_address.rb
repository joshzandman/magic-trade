# frozen_string_literal: true

# US destination address shared by users (default) and orders (snapshot).
module ShippingAddress
  extend ActiveSupport::Concern

  FIELDS = %i[
    ship_to_name ship_to_line1 ship_to_line2
    ship_to_city ship_to_state ship_to_postal_code ship_to_email
  ].freeze

  REQUIRED_FIELDS = %i[
    ship_to_name ship_to_line1 ship_to_city ship_to_state ship_to_postal_code
  ].freeze

  US_STATES = %w[
    AL AK AZ AR CA CO CT DE DC FL GA HI ID IL IN IA KS KY LA ME MD
    MA MI MN MS MO MT NE NV NH NJ NM NY NC ND OH OK OR PA RI SC SD
    TN TX UT VT VA WA WV WI WY
  ].freeze

  POSTAL_FORMAT = /\A\d{5}(?:-\d{4})?\z/

  included do
    before_validation :normalize_shipping_address
  end

  class_methods do
    def shipping_address_from(attrs)
      source = attrs.respond_to?(:to_unsafe_h) ? attrs.to_unsafe_h : attrs
      source = source.to_h if source.respond_to?(:to_h)
      FIELDS.index_with { |field| source[field].presence || source[field.to_s].presence }
    end
  end

  def shipping_address_attributes
    FIELDS.index_with { |field| public_send(field) }
  end

  def shipping_address_present?
    REQUIRED_FIELDS.any? { |field| public_send(field).present? }
  end

  def shipping_address_complete?
    REQUIRED_FIELDS.all? { |field| public_send(field).present? }
  end

  def assign_shipping_address(attrs)
    assign_attributes(self.class.shipping_address_from(attrs))
  end

  def formatted_mailing_address
    return if ship_to_line1.blank?

    city_line = [ ship_to_city, [ ship_to_state, ship_to_postal_code ].compact_blank.join(" ") ].compact_blank.join(", ")
    [ ship_to_name, ship_to_line1, ship_to_line2, city_line ].compact_blank
  end

  def formatted_mailing_address_text
    formatted_mailing_address&.join("\n")
  end

  def formatted_shipping_address
    lines = formatted_mailing_address
    return if lines.blank?

    lines + [ ship_to_email ].compact_blank
  end

  def formatted_shipping_address_text
    formatted_shipping_address&.join("\n")
  end

  private

  def normalize_shipping_address
    self.ship_to_name = ship_to_name.to_s.squish.presence
    self.ship_to_line1 = ship_to_line1.to_s.squish.presence
    self.ship_to_line2 = ship_to_line2.to_s.squish.presence
    self.ship_to_city = ship_to_city.to_s.squish.presence
    self.ship_to_state = ship_to_state.to_s.upcase.gsub(/[^A-Z]/, "").slice(0, 2).presence
    self.ship_to_postal_code = ship_to_postal_code.to_s.strip.presence
    self.ship_to_email = ship_to_email.to_s.strip.downcase.presence
  end

  def validate_shipping_address(required:)
    return if !required && !shipping_address_present?

    REQUIRED_FIELDS.each do |field|
      errors.add(field, "can't be blank") if public_send(field).blank?
    end

    if ship_to_state.present? && US_STATES.exclude?(ship_to_state)
      errors.add(:ship_to_state, "must be a US state")
    end
    if ship_to_postal_code.present? && ship_to_postal_code !~ POSTAL_FORMAT
      errors.add(:ship_to_postal_code, "must be a 5-digit ZIP code")
    end
    if ship_to_email.present? && ship_to_email !~ URI::MailTo::EMAIL_REGEXP
      errors.add(:ship_to_email, "is not a valid email")
    end
  end
end
