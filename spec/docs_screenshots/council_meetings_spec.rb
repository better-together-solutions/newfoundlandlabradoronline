# frozen_string_literal: true

require 'rails_helper'

# rubocop:disable RSpec/ExampleLength, RSpec/MultipleExpectations
# Documentation screenshots for the council meetings tab (desktop and mobile, plain and annotated).
#
#   RUN_DOCS_SCREENSHOTS=1 ./bin/dc-run bundle exec rspec spec/docs_screenshots/council_meetings_spec.rb
#
# Assets land in docs/screenshots/{desktop,mobile}/. Open each PNG and confirm the target is in frame.
RSpec.describe 'Documentation screenshots for council meetings', :js, type: :feature do
  include RequestSpecHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:locale) { I18n.default_locale }

  # Between the fixture meetings, so one is still to come and one has passed.
  around { |example| travel_to(Time.zone.parse('2026-10-01 12:00')) { example.run } }

  before do
    skip 'set RUN_DOCS_SCREENSHOTS=1 to capture documentation screenshots' unless ENV['RUN_DOCS_SCREENSHOTS']

    configure_host_platform.update!(privacy: 'public')
    corner_brook_council
    import_meetings
    visit "/#{locale}/e/municipalities/nl/corner-brook/meetings"
  end

  def captured(slug, callouts, scroll_to: nil)
    paths = DocsScreenshots.capture(page, slug, callouts:) do
      page.execute_script("document.querySelector('#{scroll_to}').scrollIntoView({ block: 'center' })") if scroll_to
    end
    paths.map { |path| File.size(path) }
  end

  it 'captures the meetings timeline with its filters' do
    callouts = [{ selector: '#meeting-filters', title: 'One toggle per meeting type, all on' },
                { selector: '#meetings-timeline', title: 'One timeline; documents link to the portal' },
                { selector: '.meeting-upcoming', title: 'Only meetings still to come are badged' }]

    expect(captured('council_meetings', callouts, scroll_to: '#council-meetings')).to all(be > 10_000)
  end

  it 'captures the timeline with one meeting type switched off' do
    find('#meeting-filter-meeting-committee_of_the_whole').click
    expect(page).to have_css('#meeting-filter-meeting-committee_of_the_whole[aria-pressed="false"]')
    page.has_css?('.meeting-row[hidden]', visible: :hidden, minimum: 1, wait: 5)

    callouts = [{ selector: '#meeting-filters', title: 'Committee of the Whole switched off' }]

    expect(captured('council_meetings_filtered', callouts, scroll_to: '#council-meetings')).to all(be > 10_000)
  end

  it 'captures the year filter once meetings span more than one year' do
    NewfoundlandLabradorOnline::Meeting.order(:starts_at).first.update!(starts_at: Time.zone.parse('2021-03-01 19:00'))
    visit "/#{locale}/e/municipalities/nl/corner-brook/meetings"
    callouts = [{ selector: '#meeting-years', title: 'Recent and upcoming by default; older years on request' }]

    expect(captured('council_meetings_years', callouts, scroll_to: '#council-meetings')).to all(be > 10_000)
  end

  it 'captures an eScribe recording waiting for the viewer to load it' do
    meeting = NewfoundlandLabradorOnline::Meeting.find_by!(source_id: '11111111-aaaa-4aaa-8aaa-000000000001')
    meeting.recordings.destroy_all
    ref = '36ef51ea-96f9-4df4-a7ee-54aa0f96d00f'
    meeting.update!(starts_at: 1.week.ago, details: { 'video_urls' => [
                      NewfoundlandLabradorOnline::Meetings::VideoProvider::EscribeIsi.embed_url(ref)
                    ] })
    NewfoundlandLabradorOnline::Meetings::RecordingSync.link_stored(source: 'cornerbrook', apply: true)
    visit "/#{locale}/e/municipalities/nl/corner-brook/meetings/#{meeting.id}"
    callouts = [{ selector: '#meeting-video', title: 'Nothing loads from eScribe until the viewer asks' }]

    expect(captured('council_meeting_escribe_video', callouts, scroll_to: '#meeting-recording')).to all(be > 10_000)

    expect(page).to have_no_css('#meeting-video iframe')
    click_button 'meeting-video-load'

    expect(page).to have_css("#meeting-video iframe[src*='#{ref}']")
  end

  def enrich_first_meeting_for(meeting)
    vtt = Rails.root.join('spec/fixtures/meetings/youtube_auto.vtt').read
    NewfoundlandLabradorOnline::Meetings::RecordingEnricher.new(
      metadata: { 'abc123xyz00' => { 'live_status' => 'was_live', 'duration' => 1740,
                                     'captions' => { 'en' => { 'source' => 'youtube_auto', 'vtt' => vtt } } } },
      apply: true
    ).call
    visit "/#{locale}/e/municipalities/nl/corner-brook/meetings/#{meeting.id}"
  end

  it 'captures the meeting page with the recording and the open transcript' do
    meeting = NewfoundlandLabradorOnline::Meeting.find_by!(source_id: '11111111-aaaa-4aaa-8aaa-000000000001')
    enrich_first_meeting_for(meeting)
    find('#meeting-transcript-details summary').click
    callouts = [{ selector: '#meeting-recording', title: 'Privacy-enhanced player with a watch link' },
                { selector: '#meeting-transcript', title: 'Collapsed transcript with timestamps, marked automatic' }]

    expect(captured('council_meeting_page', callouts, scroll_to: '#meeting-transcript')).to all(be > 10_000)
  end

  it 'captures the council as host on its event page' do
    meeting = NewfoundlandLabradorOnline::Meeting.find_by!(source_id: '11111111-aaaa-4aaa-8aaa-000000000001')
    visit better_together.event_path(meeting.event, locale:)
    callouts = [{ selector: '#event-description', title: 'Documents, all-meetings link and the recording' },
                { selector: '.municipality-host-card', title: 'Council host card links to the municipality page' }]

    expect(captured('council_meeting_event_host', callouts, scroll_to: '.municipality-host-card')).to all(be > 10_000)
  end
end
# rubocop:enable RSpec/ExampleLength, RSpec/MultipleExpectations
