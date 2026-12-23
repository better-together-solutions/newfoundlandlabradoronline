# frozen_string_literal: true

require 'uri'

module NewfoundlandLabradorOnline
  module Meetings
    module VideoProvider
      # Meeting video hosted by eScribe (iSi Live), framed from the portal's stand-alone player page. That page loads
      # the city's analytics, so it is only requested once the viewer asks for it.
      module EscribeIsi
        # Portals whose player may be framed. A new one also needs its CSP frame_src entry (config/initializers).
        ORIGIN = 'https://pub-stjohns.escribemeetings.com'
        PLAYER_PATH = '/Players/ISIStandAlonePlayer.aspx'
        ID = /\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/

        module_function

        def key = 'escribe_isi'
        def display_name = 'eScribe'
        def frame_origin = ORIGIN
        def watch_url(ref) = embed_url(ref)
        def embed_url(ref) = "#{ORIGIN}#{PLAYER_PATH}?Id=#{ref}"
        def click_to_load? = true
        def reports_live_status? = false

        # The meeting id in a player link on a known portal, or nil.
        def reference_from(url)
          uri = URI.parse(url.to_s)
          return unless player_link?(uri)

          id = URI.decode_www_form(uri.query.to_s).to_h['Id']
          id if id&.match?(ID)
        rescue URI::InvalidURIError
          nil
        end

        def player_link?(uri)
          uri.is_a?(URI::HTTPS) && "https://#{uri.host.to_s.downcase}" == ORIGIN && uri.path == PLAYER_PATH
        end
      end
    end
  end
end
