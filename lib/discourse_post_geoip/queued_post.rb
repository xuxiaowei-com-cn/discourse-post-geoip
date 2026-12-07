# frozen_string_literal: true

module DiscoursePostGeoip
  # Carries the captured request context across the review queue.
  #
  # A post that needs approval is not created while the author's request is
  # handled: a ReviewableQueuedPost is stored, and the post is created later by
  # PostCreator when a moderator approves it. The context captured by
  # RequestContext would be gone by then (and the approving request belongs to
  # the moderator, not to the author), so it is kept in the payload of the
  # reviewable. ReviewableQueuedPost#create_options hands the payload to
  # PostCreator, which passes it to the post_created hook on approval.
  module QueuedPost
    module_function

    def store(reviewable)
      return if !SiteSetting.discourse_post_geoip_enabled
      return if !reviewable.is_a?(::ReviewableQueuedPost)

      context = RequestContext.current
      return if context.blank?

      payload = reviewable.payload || {}
      return if payload[RequestContext::PAYLOAD_KEY].present?

      # update_columns skips the callbacks of ReviewableQueuedPost (which only
      # care about the post content) and keeps the timestamps untouched.
      reviewable.update_columns(payload: payload.merge(RequestContext::PAYLOAD_KEY => context))
    rescue StandardError => e
      Discourse.warn_exception(
        e,
        message:
          "discourse-post-geoip could not store the request context of #{reviewable&.id}",
      )
    end
  end
end
