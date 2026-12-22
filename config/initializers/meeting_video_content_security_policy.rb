# frozen_string_literal: true

# St. John's meeting videos play in eScribe's own page (see Meetings::VideoProvider::EscribeIsi), framed on request.
BetterTogether.register_content_security_policy_sources(:frame_src, 'https://pub-stjohns.escribemeetings.com')
