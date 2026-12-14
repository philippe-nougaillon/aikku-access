# frozen_string_literal: true

class FieldValueComponent < ApplicationComponent
  YOUTUBE_EMBED_HOSTS = %w[www.youtube.com youtube.com www.youtube-nocookie.com youtube-nocookie.com].freeze
  SAFE_SIGNATURE_REGEX = /\Adata:image\/(?:png|jpeg|jpg|gif|webp);base64,[A-Za-z0-9+\/=\s]+\z/.freeze
  SAFE_COLOR_REGEX = /\A(?:#[0-9a-fA-F]{3}(?:[0-9a-fA-F]{3})?(?:[0-9a-fA-F]{2})?|[a-zA-Z]{3,20})\z/.freeze
  QR_SVG_TAGS = %w[svg path rect g].freeze
  QR_SVG_ATTRIBUTES = %w[xmlns version viewbox viewBox width height shape-rendering d fill stroke class].freeze

  attr_reader :field, :value, :table, :record_index, :is_link, :context

  def initialize(field:, value:, table: nil, record_index: nil, is_link: false, context: :table)
    @field = field
    @value = value
    @table = table
    @record_index = record_index
    @is_link = is_link
    @context = context # :table, :card, :detail
  end

  def blob
    @blob ||= Blob.find_by(id: @value)
  end

  def valid_date?
    Value.is_valid_date?(@value)
  end

  def formatted_date
    l(@value.to_date) if @value.present? && valid_date?
  rescue Date::Error, TypeError
    nil
  end

  def status_color
    items = @field.items_splitted.map { |e| e.split(':') }.to_h
    Field.bootstrap_class(items[@value])
  end

  def safe_url?
    return false if @value.blank?

    uri = URI.parse(@value.to_s.strip)
    %w[http https].include?(uri.scheme&.downcase) && uri.host.present?
  rescue URI::InvalidURIError, ArgumentError
    false
  end

  def uri_host
    URI.parse(@value.to_s.strip).host
  rescue URI::InvalidURIError, ArgumentError
    @value
  end

  def safe_signature?
    @value.present? && @value.to_s.match?(SAFE_SIGNATURE_REGEX)
  end

  def safe_color
    color = @value.to_s.strip
    color.match?(SAFE_COLOR_REGEX) ? color : "transparent"
  end

  def sanitized_qrcode
    helpers.sanitize(@value.to_s, tags: QR_SVG_TAGS, attributes: QR_SVG_ATTRIBUTES)
  end

  def linked_table
    @linked_table ||= Table.find_by(id: @field.relation&.relation_with_id)
  end

  def linked_record_label
    @linked_record_label ||= @field.get_linked_table_record(@value.to_i)
  end

  def youtube_embed?
    return false if @value.blank?

    uri = URI.parse(@value.to_s.strip)
    uri.scheme&.downcase == "https" &&
      YOUTUBE_EMBED_HOSTS.include?(uri.host&.downcase) &&
      uri.path.to_s.start_with?("/embed/")
  rescue URI::InvalidURIError, ArgumentError
    false
  end

  def tags
    @value.to_s.split(', ')
  end

  def star_count
    @value.to_i.clamp(0, 5)
  end

  def text_long_value
    @context == :table ? helpers.truncate(@value, length: 80) : @value
  end

  def image_thumbnail_size
    @context == :table ? [100, 100] : [200, 250]
  end

  def details_link?
    @is_link && @table.present? && @record_index.present?
  end

  def details_path
    return unless details_link?

    helpers.details_table_path(@table, record_index: @record_index)
  end
end
