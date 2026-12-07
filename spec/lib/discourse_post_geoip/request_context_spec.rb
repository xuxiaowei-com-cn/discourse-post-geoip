# frozen_string_literal: true

require "rails_helper"

RSpec.describe DiscoursePostGeoip::RequestContext do
  before do
    SiteSetting.discourse_post_geoip_enabled = true
    SiteSetting.discourse_post_geoip_request_headers = "CF-Connecting-IP"
  end

  after do
    described_class.clear
    SiteSetting.discourse_post_geoip_request_headers = ""
    SiteSetting.discourse_post_geoip_enabled = false
  end

  def request_with(headers: {}, ip: "114.114.114.114", user_agent: "Mozilla/5.0", referer: nil)
    Struct.new(:headers, :remote_ip, :user_agent, :env).new(
      headers,
      ip,
      user_agent,
      { "HTTP_REFERER" => referer },
    )
  end

  describe ".capture" do
    it "keeps the request values until cleared" do
      described_class.capture(
        request_with(
          headers: {
            "CF-Connecting-IP" => "203.0.113.5",
          },
          referer: "https://example.com/t/hello/1",
        ),
      )

      expect(described_class.current).to eq(
        "ip_address" => "114.114.114.114",
        "user_agent" => "Mozilla/5.0",
        "referer" => "https://example.com/t/hello/1",
        "request_headers" => {
          "CF-Connecting-IP" => ["203.0.113.5"],
        },
      )

      described_class.clear

      expect(described_class.current).to be_nil
    end

    it "only keeps the values that are present" do
      described_class.capture(request_with(headers: {}, referer: nil))

      expect(described_class.current).to eq(
        "ip_address" => "114.114.114.114",
        "user_agent" => "Mozilla/5.0",
      )
    end

    it "does not capture anything while the plugin is disabled" do
      SiteSetting.discourse_post_geoip_enabled = false

      described_class.capture(request_with)

      expect(described_class.current).to be_nil
    end

    it "never raises" do
      request = request_with
      def request.headers
        raise "boom"
      end

      expect { described_class.capture(request) }.not_to raise_error
      expect(described_class.current).to be_nil
    end
  end

  describe ".from_options" do
    it "reads the context that was stored in the reviewable payload" do
      context = {
        "ip_address" => "114.114.114.114",
        "request_headers" => {
          "CF-Connecting-IP" => ["203.0.113.5"],
        },
      }

      expect(described_class.from_options({ discourse_post_geoip: context })).to eq(context)
    end

    it "returns nil when the options hold no context" do
      expect(described_class.from_options({ ip_address: "114.114.114.114" })).to be_nil
    end
  end
end
