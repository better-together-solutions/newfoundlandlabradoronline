# frozen_string_literal: true

module NewfoundlandLabradorOnline
  module Meetings
    # Fetches eScribe captions for recent meetings, which can appear some days after the video. Older meetings are
    # backfilled by an operator with nlo:meetings:captions. Scheduled in config/sidekiq_scheduler.yml.
    class CaptionsJob < ApplicationJob
      LOOKBACK = 30.days
      LIMIT = 25

      queue_as :maintenance

      def perform
        result = EscribeCaptions.new(apply: true, since: LOOKBACK.ago, limit: LIMIT).call
        Rails.logger.info("[meetings] captions: #{result.counts.map { |name, count| "#{name}=#{count}" }.join(' ')}")
      end
    end
  end
end
