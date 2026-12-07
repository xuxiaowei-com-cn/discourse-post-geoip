# frozen_string_literal: true

require "rails_helper"

RSpec.describe DiscoursePostGeoip::QueuedPost do
  fab!(:user) { Fabricate(:user) }

  before do
    SiteSetting.discourse_post_geoip_enabled = true
    SiteSetting.discourse_post_geoip_request_headers = "CF-Connecting-IP"
  end

  after do
    DiscoursePostGeoip::RequestContext.clear
    SiteSetting.discourse_post_geoip_request_headers = ""
    SiteSetting.discourse_post_geoip_enabled = false
  end

  def request_with(headers: { "CF-Connecting-IP" => "203.0.113.5" })
    Struct.new(:headers, :remote_ip, :user_agent, :env).new(
      headers,
      "114.114.114.114",
      "Mozilla/5.0",
      { "HTTP_REFERER" => nil },
    )
  end

  def capture_request
    DiscoursePostGeoip::RequestContext.capture(request_with)
  end

  describe ".store" do
    it "copies the captured request context to the payload of the reviewable" do
      reviewable = Fabricate(:reviewable_queued_post, target_created_by: user)

      capture_request
      described_class.store(reviewable)

      expect(reviewable.reload.payload["discourse_post_geoip"]).to eq(
        "ip_address" => "114.114.114.114",
        "user_agent" => "Mozilla/5.0",
        "request_headers" => {
          "CF-Connecting-IP" => ["203.0.113.5"],
        },
      )
    end

    it "does not replace a context that was already stored" do
      reviewable =
        Fabricate(
          :reviewable_queued_post,
          target_created_by: user,
          payload: {
            raw: "hello world post contents.",
            "discourse_post_geoip" => {
              "ip_address" => "223.5.5.5",
            },
          },
        )

      capture_request
      described_class.store(reviewable)

      expect(reviewable.reload.payload["discourse_post_geoip"]).to eq(
        "ip_address" => "223.5.5.5",
      )
    end

    it "does nothing when no request context was captured" do
      reviewable = Fabricate(:reviewable_queued_post, target_created_by: user)

      expect { described_class.store(reviewable) }.not_to change {
        reviewable.reload.payload
      }
    end

    it "ignores reviewables that are not queued posts" do
      reviewable = Fabricate(:reviewable)

      capture_request

      expect { described_class.store(reviewable) }.not_to change {
        reviewable.reload.payload
      }
    end

    it "does nothing while the plugin is disabled" do
      reviewable = Fabricate(:reviewable_queued_post, target_created_by: user)

      capture_request
      SiteSetting.discourse_post_geoip_enabled = false

      expect { described_class.store(reviewable) }.not_to change {
        reviewable.reload.payload
      }
    end
  end
end
