# frozen_string_literal: true

module DiscoursePostGeoip
  # Reads the request headers listed in the
  # discourse_post_geoip_request_headers site setting. The values are captured
  # with the rest of the request by RequestContext, so the post_created hook can
  # persist them.
  #
  # The values are stored in the database only and are never serialized to the
  # client.
  module RequestHeaders
    NAME_PATTERN = /\A[A-Za-z0-9_-]+\z/

    module_function

    # Returns { "CF-Connecting-IP" => ["203.0.113.5"] } with the configured
    # headers that are present in the request, or nil when there is none.
    def read(request)
      return if request.nil?
      return if !SiteSetting.discourse_post_geoip_enabled

      names = header_names
      return if names.empty?

      headers = request.headers
      values = {}

      names.each do |name|
        parts = normalize_values(header_value(headers, name))
        values[name] = parts if parts.present?
      end

      values.presence
    end

    # The setting is a list setting, stored as a pipe separated string.
    def header_names
      SiteSetting
        .discourse_post_geoip_request_headers
        .to_s
        .split("|")
        .map(&:strip)
        .select { |name| NAME_PATTERN.match?(name) }
        .uniq
    end

    # Header names are compared case-insensitively; the Rack env form
    # ("HTTP_CF_CONNECTING_IP") matches "CF-Connecting-IP".
    def header_value(headers, name)
      wanted = normalize_name(name)

      headers.each do |key, value|
        return value if normalize_name(key) == wanted
      end

      nil
    end

    def normalize_name(name)
      name.to_s.strip.sub(/\AHTTP_/i, "").upcase.tr("-", "_")
    end

    # Every header value is stored as an array, so a repeated header is kept
    # instead of being stringified by Array#to_s. Rack exposes a repeated
    # header as an array on some servers; single values become one element.
    def normalize_values(value)
      case value
      when nil
        []
      when Array
        value.flatten.map { |part| part.to_s.strip }.reject(&:blank?)
      else
        [value.to_s.strip].reject(&:blank?)
      end
    end
  end
end
