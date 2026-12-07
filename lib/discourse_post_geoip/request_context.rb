# frozen_string_literal: true

module DiscoursePostGeoip
  # The values of the create request that are only reachable from the
  # controller: the author's IP address, User-Agent, Referer and the configured
  # request headers.
  #
  # They are captured while the request is handled, because the post_created
  # hook does not always run in the same request: posts that need approval are
  # not created when they are submitted. Discourse stores a
  # ReviewableQueuedPost instead and creates the post later, when a moderator
  # approves it (see QueuedPost).
  module RequestContext
    STORE_KEY = :discourse_post_geoip_request_context

    # The key of the context in the reviewable payload. ReviewableQueuedPost
    # passes the payload to PostCreator as its options, so the same key is used
    # to read the context back from the post_created options.
    PAYLOAD_KEY = "discourse_post_geoip"

    module_function

    # Never raises: reading the request must not be able to break posting.
    def capture(request)
      Thread.current[STORE_KEY] = read(request)
    rescue StandardError => e
      Thread.current[STORE_KEY] = nil
      report(e)
    end

    def current
      Thread.current[STORE_KEY]
    end

    def clear
      Thread.current[STORE_KEY] = nil
    end

    # Returns { "ip_address" => ..., "user_agent" => ..., "referer" => ...,
    # "request_headers" => { ... } } with the values that are present, or nil
    # when there is none.
    def read(request)
      return if request.nil?
      return if !SiteSetting.discourse_post_geoip_enabled

      {
        "ip_address" => request.remote_ip.presence,
        "user_agent" => request.user_agent.presence,
        "referer" => request.env["HTTP_REFERER"].presence,
        "request_headers" => RequestHeaders.read(request),
      }.compact_blank.presence
    end

    # Reads the context back from the options of the post_created hook. The
    # options are the symbolized ReviewableQueuedPost payload, so the context
    # itself still has string keys.
    def from_options(opts)
      return if !opts.is_a?(Hash)

      context = opts[PAYLOAD_KEY.to_sym] || opts[PAYLOAD_KEY]
      context if context.is_a?(Hash)
    end

    def report(error)
      Discourse.warn_exception(
        error,
        message: "discourse-post-geoip could not read the request context",
      )
    rescue StandardError
      nil
    end
  end
end
