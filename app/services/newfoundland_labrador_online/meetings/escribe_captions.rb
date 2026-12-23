# frozen_string_literal: true

require 'digest'
require 'net/http'
require 'uri'

module NewfoundlandLabradorOnline
  module Meetings
    # Stores the captions eScribe publishes beside a meeting video. The player page names the video file and the
    # captions sit next to it on the iSi Live file host. Read only upstream and paced. Dry unless apply: true.
    class EscribeCaptions
      CAPTION_HOST = 'https://video.isilive.ca'
      SOURCE = 'escribe_auto'
      MAX_BYTES = 5.megabytes
      MAX_FAILURES_IN_A_ROW = 5
      TIMEOUT = 30
      RECHECK_AFTER = 20.hours

      Result = Struct.new(:checked, :captions, :missing, :failed, keyword_init: true) do
        def counts = { checked:, captions:, missing:, failed: }
      end

      # since: only meetings from then on, checking again until captions appear. Without it, each video is tried once.
      def initialize(apply: false, since: nil, limit: nil, pause: 1.0, fetcher: nil)
        @apply = apply
        @since = since
        @limit = limit
        @pause = pause
        @fetcher = fetcher || method(:get)
        @result = Result.new(checked: 0, captions: 0, missing: 0, failed: 0)
      end

      def call
        failures = 0
        candidates.each do |recording|
          failures = import(recording) ? 0 : failures + 1
          break if failures >= MAX_FAILURES_IN_A_ROW
        end
        @result
      end

      def candidates
        due = uncaptioned.where(fetched_at: nil)
        due = due.or(uncaptioned.where(fetched_at: ...RECHECK_AFTER.ago)) if @since
        due.limit(@limit).to_a
      end

      private

      # Finished meetings' eScribe videos with no captions yet, newest first.
      def uncaptioned
        held = { starts_at: (@since || Time.zone.at(0))..12.hours.ago }
        MeetingRecording.where(provider: 'escribe_isi').where.missing(:captions).joins(:meeting)
                        .where(Meeting.table_name => held).order(Meeting.arel_table[:starts_at].desc)
      end

      def import(recording)
        @result.checked += 1
        vtt = captions_for(recording)
        vtt ? store(recording, vtt) : @result.missing += 1
        recording.update!(fetched_at: Time.current) if @apply
        true
      rescue StandardError => e
        @result.failed += 1
        Rails.logger.warn("[meetings] captions for recording #{recording.id}: #{e.class}: #{e.message}")
        false
      end

      def captions_for(recording)
        url = caption_url(fetch(recording.embed_url))
        body = url && fetch(url, missing_ok: true)
        # Files before 2023 have no WEBVTT header line, so look for a cue timing instead.
        body if body&.match?(Vtt::TIMING)
      end

      def caption_url(page)
        return unless page

        client = page[/data-client_id="([a-z0-9_-]+)"/i, 1]
        file = page[%r{data-file_name="([^"/]+)"}i, 1]
        "#{CAPTION_HOST}/#{client}/#{ERB::Util.url_encode(CGI.unescapeHTML(file))}.vtt" if client && file
      end

      def fetch(url, missing_ok: false)
        sleep(@pause)
        status, body = @fetcher.call(url)
        return body.to_s.dup.force_encoding(Encoding::UTF_8).scrub if status == 200
        return if status == 404 && missing_ok

        raise "HTTP #{status} from #{URI(url).host}"
      end

      def get(url)
        uri = URI(url)
        Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: TIMEOUT, read_timeout: TIMEOUT) do |http|
          http.request_get(uri.request_uri, 'User-Agent' => EscribeSource::USER_AGENT) do |response|
            return [response.code.to_i, read_capped(response)]
          end
        end
      end

      def read_capped(response)
        body = +''
        response.read_body do |chunk|
          body << chunk
          raise 'response too large' if body.bytesize > MAX_BYTES
        end
        body
      end

      def store(recording, vtt)
        cues = Vtt.parse(vtt.delete_prefix("\uFEFF"), rolling: false)
        return @result.missing += 1 if cues.empty?

        @result.captions += 1
        return unless @apply

        recording.captions.create!(language: 'en', source: SOURCE, cues:, body: Vtt.plain_text(cues),
                                   raw_checksum: Digest::SHA256.hexdigest(vtt), fetched_at: Time.current)
      end
    end
  end
end
