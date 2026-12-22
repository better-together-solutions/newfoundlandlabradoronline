# frozen_string_literal: true

module NewfoundlandLabradorOnline
  module Meetings
    # Keeps a meeting's recordings in step with the video links its source lists. Links no provider recognises are
    # ignored, and a recording matched by hand is never rewritten or removed.
    class RecordingSync
      def initialize(meeting, urls)
        @meeting = meeting
        @urls = Array(urls)
      end

      # Links recordings from the video links already stored on a source's meetings, for providers added after the
      # import. Returns how many meetings have a recognised link; writes only when apply: true.
      def self.link_stored(source:, apply: false)
        linked = Meeting.where(source:).includes(:recordings).find_each.select do |meeting|
          Array(meeting.details['video_urls']).any? { |url| VideoProvider.identify(url) }
        end
        linked.each { |meeting| new(meeting, meeting.details['video_urls']).call } if apply
        linked.size
      end

      def call
        wanted = @urls.filter_map { |url| identify(url) }
        @meeting.recordings.select do |rec|
          rec.match_method == 'source_link' && wanted.exclude?([rec.provider, rec.provider_ref])
        end
                .each(&:destroy!)
        wanted.each { |provider, ref| upsert(provider, ref) }
      end

      private

      def identify(url)
        provider = VideoProvider.identify(url)
        [provider.key, provider.reference_from(url)] if provider
      end

      def upsert(key, ref)
        provider = VideoProvider.fetch(key)
        recording = @meeting.recordings.find_or_initialize_by(provider: key, provider_ref: ref)
        return if recording.persisted? && recording.match_method == 'manual'

        recording.assign_attributes(watch_url: provider.watch_url(ref), embed_url: provider.embed_url(ref))
        # A provider that reports no status of its own follows the clock on every sync.
        if recording.new_record? || !provider.reports_live_status?
          recording.live_status = @meeting.starts_at > Time.current ? 'upcoming' : 'past'
        end
        recording.save!
      end
    end
  end
end
