# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'eScribe meeting recordings', type: :request do
  include RequestSpecHelper

  let(:provider) { NewfoundlandLabradorOnline::Meetings::VideoProvider::EscribeIsi }
  let(:ref) { '36ef51ea-96f9-4df4-a7ee-54aa0f96d00f' }
  let(:meeting) { NewfoundlandLabradorOnline::Meeting.find_by!(source_id: '11111111-aaaa-4aaa-8aaa-000000000001') }
  let(:page_path) { "/#{I18n.default_locale}/e/municipalities/nl/corner-brook/meetings/#{meeting.id}" }

  before do
    configure_host_platform.update!(privacy: 'public')
    corner_brook_council
    import_meetings
    meeting.recordings.destroy_all
    meeting.update!(starts_at: 1.week.ago, details: { 'video_urls' => [provider.embed_url(ref)] })
  end

  it 'accepts only player links on a known portal', :aggregate_failures do
    expect(provider.reference_from(provider.embed_url(ref))).to eq(ref)
    expect(provider.reference_from("https://evil.example/Players/ISIStandAlonePlayer.aspx?Id=#{ref}")).to be_nil
    expect(provider.reference_from("#{provider::ORIGIN}/Players/ISIStandAlonePlayer.aspx?Id=abc")).to be_nil
  end

  # rubocop:disable-next RSpec/ExampleLength
  it 'links stored video links only when applied, and only once', :aggregate_failures do
    sync = NewfoundlandLabradorOnline::Meetings::RecordingSync
    expect { expect(sync.link_stored(source: 'cornerbrook')).to eq(1) }
      .not_to change(NewfoundlandLabradorOnline::MeetingRecording, :count)

    2.times { sync.link_stored(source: 'cornerbrook', apply: true) }

    expect(meeting.recordings.reload.pluck(:provider, :provider_ref, :live_status))
      .to eq([['escribe_isi', ref, 'past']])
  end

  # rubocop:disable-next RSpec/ExampleLength
  it 'requests nothing from eScribe until the viewer asks', :aggregate_failures do
    NewfoundlandLabradorOnline::Meetings::RecordingSync.link_stored(source: 'cornerbrook', apply: true)
    get page_path

    page = Nokogiri::HTML(response.body)
    expect(page.at_css('#meeting-video-load')).to be_present
    expect(page.css('#meeting-video iframe')).to be_empty
    expect(page.at_css('#meeting-video-notice').text).to include('eScribe')
    expect(response.body).to include(provider.embed_url(ref))
    policy = response.headers.values_at('Content-Security-Policy', 'Content-Security-Policy-Report-Only').join
    expect(policy).to include(provider::ORIGIN)
  end

  it 'keeps the player out of the event description', :aggregate_failures do
    NewfoundlandLabradorOnline::Meetings::RecordingSync.link_stored(source: 'cornerbrook', apply: true)
    platform = meeting.event.platform
    block = NewfoundlandLabradorOnline::Meetings::RecordingBlock.new(platform, meeting.reload)

    expect(block.ids).to be_empty
  end
end
