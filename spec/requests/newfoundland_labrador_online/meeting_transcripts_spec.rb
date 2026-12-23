# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'eScribe meeting transcripts' do
  include RequestSpecHelper

  let(:meeting) { NewfoundlandLabradorOnline::Meeting.find_by!(source_id: '11111111-aaaa-4aaa-8aaa-000000000001') }
  let(:index_path) { '/en/e/municipalities/nl/corner-brook/meetings' }
  let(:recording) do
    provider = NewfoundlandLabradorOnline::Meetings::VideoProvider::EscribeIsi
    ref = '36ef51ea-96f9-4df4-a7ee-54aa0f96d00f'
    meeting.recordings.destroy_all
    meeting.recordings.create!(provider: provider.key, provider_ref: ref, watch_url: provider.watch_url(ref),
                               embed_url: provider.embed_url(ref), live_status: 'past', match_method: 'source_link')
  end

  before do
    configure_host_platform
    corner_brook_council
    import_meetings
    recording
  end

  def link_label
    row = "##{ActionView::RecordIdentifier.dom_id(meeting)}"
    Nokogiri::HTML(response.body).at_css("#{row} .meeting-details-link")&.text
  end

  it 'offers only the recording until there is a transcript' do
    get index_path

    expect(link_label).to eq('Recording')
  end

  # rubocop:disable-next RSpec/ExampleLength
  it 'offers the transcript once captions are stored, and shows it on the meeting', :aggregate_failures do
    recording.captions.create!(language: 'en', source: 'escribe_auto', body: 'Aye.', raw_checksum: 'a' * 64,
                               cues: [{ 'start_ms' => 1000, 'end_ms' => 2000, 'text' => 'Aye.' }],
                               fetched_at: Time.current)

    get index_path
    expect(link_label).to eq('Recording and transcript')

    get "#{index_path}/#{meeting.id}"
    expect(response.body).to include('meeting-transcript-notice', 'Aye.')
  end
end
