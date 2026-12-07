# frozen_string_literal: true

module DiscoursePostGeoip
  # Captures the values that are only reachable from the request: the IP
  # address, User-Agent, Referer and the configured request headers. They are
  # used by the post_created hook, and kept on the reviewable when the post is
  # held for approval (see QueuedPost).
  module PostsControllerExtension
    def create
      DiscoursePostGeoip::RequestContext.capture(request)
      super
    ensure
      DiscoursePostGeoip::RequestContext.clear
    end
  end
end
