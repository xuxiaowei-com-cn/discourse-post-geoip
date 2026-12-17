# frozen_string_literal: true

module DiscoursePostGeoip
  # The IP address that was used when a post was created.
  #
  # Discourse does not persist the IP address of a post itself, so this plugin
  # stores it in its own table.
  #
  # +post_number+ is the 1-based floor of the post inside its topic, so the
  # record of the topic itself has +post_number+ 1.
  class Record < ActiveRecord::Base
    self.table_name = "discourse_post_geoip_records"

    belongs_to :post, class_name: "Post"
    belongs_to :user, class_name: "User", optional: true

    validates :topic_id, presence: true
    validates :post_id, presence: true, uniqueness: true
    validates :ip_address, presence: true
    # Optional because records created before the column existed, or whose post
    # was hard-deleted, have no floor number.
    validates :post_number,
              numericality: {
                only_integer: true,
                greater_than: 0,
              },
              allow_nil: true

    def ip
      ip_address&.to_s
    end
  end
end

# == Schema Information
#
# Table name: discourse_post_geoip_records
#
#  id              :bigint           not null, primary key
#  city            :string
#  country         :string
#  geolocated_ip   :inet
#  ip_address      :inet             not null
#  post_number     :integer
#  referer         :text
#  region          :string
#  request_headers :jsonb
#  user_agent      :text
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#  post_id         :integer          not null
#  topic_id        :integer          not null
#  user_id         :integer
#
# Indexes
#
#  index_discourse_post_geoip_records_on_post_id   (post_id) UNIQUE
#  index_discourse_post_geoip_records_on_topic_id  (topic_id)
#  index_discourse_post_geoip_records_on_user_id   (user_id)
#
