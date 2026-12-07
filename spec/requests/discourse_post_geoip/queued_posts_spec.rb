# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Posts held for approval" do
  fab!(:user) { Fabricate(:user, refresh_auto_groups: true) }
  fab!(:admin) { Fabricate(:admin) }
  fab!(:topic) { Fabricate(:topic) }

  before do
    SiteSetting.discourse_post_geoip_enabled = true
    SiteSetting.discourse_post_geoip_request_headers = "CF-Connecting-IP"
    SiteSetting.discourse_post_geoip_show_in_private_messages = true
    SiteSetting.approve_post_count = 0
    sign_in(user)
  end

  after do
    SiteSetting.discourse_post_geoip_enabled = false
    SiteSetting.discourse_post_geoip_request_headers = ""
    SiteSetting.discourse_post_geoip_show_in_private_messages = true
    SiteSetting.approve_post_count = 0
    DiscoursePostGeoip::RequestContext.clear
  end

  def create_post_request
    post "/posts.json",
         params: {
           raw: "this post is waiting for approval",
           topic_id: topic.id,
           typing_duration_msecs: 10_000,
           composer_open_duration_msecs: 10_000,
         },
         headers: {
           "CF-Connecting-IP" => "203.0.113.5",
         },
         env: {
           "REMOTE_ADDR" => "114.114.114.114",
           "HTTP_USER_AGENT" => "GeoipQueuedPost/1.0",
           "HTTP_REFERER" => "https://example.com/t/hello/1",
         }
  end

  context "when the post needs approval" do
    before { SiteSetting.approve_post_count = 1 }

    it "records the author's IP address and request details after approval" do
      create_post_request

      expect(response.status).to eq(200)
      expect(response.parsed_body["action"]).to eq("enqueued")

      queued_post = ReviewableQueuedPost.find_by!(target_created_by: user)
      expect(queued_post.payload["discourse_post_geoip"]).to include(
        "ip_address" => "114.114.114.114",
        "user_agent" => "GeoipQueuedPost/1.0",
        "referer" => "https://example.com/t/hello/1",
        "request_headers" => {
          "CF-Connecting-IP" => ["203.0.113.5"],
        },
      )

      sign_in(admin)
      put "/review/#{queued_post.id}/perform/approve_post.json",
          params: {
            version: queued_post.version,
          }

      expect(response.status).to eq(200)

      created_post = queued_post.reload.target
      record = created_post.discourse_post_geoip_record

      expect(record).to be_present
      expect(record.user_id).to eq(user.id)
      expect(record.post_number).to eq(2)
      expect(record.ip_address.to_s).to eq("114.114.114.114")
      expect(record.user_agent).to eq("GeoipQueuedPost/1.0")
      expect(record.referer).to eq("https://example.com/t/hello/1")
      expect(record.request_headers).to eq("CF-Connecting-IP" => ["203.0.113.5"])
    end

    it "does not record the approving moderator's IP address" do
      create_post_request

      queued_post = ReviewableQueuedPost.find_by!(target_created_by: user)

      sign_in(admin)
      put "/review/#{queued_post.id}/perform/approve_post.json",
          params: {
            version: queued_post.version,
          },
          env: {
            "REMOTE_ADDR" => "198.51.100.7",
          }

      expect(response.status).to eq(200)

      record = queued_post.reload.target.discourse_post_geoip_record

      expect(record).to be_present
      expect(record.ip_address.to_s).to eq("114.114.114.114")
    end
  end

  context "when the post does not need approval" do
    it "records the IP address and request details immediately" do
      create_post_request

      expect(response.status).to eq(200)
      expect(response.parsed_body["action"]).to eq("create_post")

      created_post = Post.find_by!(topic_id: topic.id, user_id: user.id)
      record = created_post.discourse_post_geoip_record

      expect(record).to be_present
      expect(record.ip_address.to_s).to eq("114.114.114.114")
      expect(record.user_agent).to eq("GeoipQueuedPost/1.0")
      expect(record.referer).to eq("https://example.com/t/hello/1")
      expect(record.request_headers).to eq("CF-Connecting-IP" => ["203.0.113.5"])
    end
  end
end
