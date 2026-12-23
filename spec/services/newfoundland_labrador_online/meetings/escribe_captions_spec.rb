# frozen_string_literal: true

require 'rails_helper'

# rubocop:disable RSpec/MultipleMemoizedHelpers

RSpec.describe NewfoundlandLabradorOnline::Meetings::EscribeCaptions do
  include RequestSpecHelper

  let(:meeting) { NewfoundlandLabradorOnline::Meeting.find_by!(source_id: '11111111-aaaa-4aaa-8aaa-000000000001') }
  let(:ref) { '36ef51ea-96f9-4df4-a7ee-54aa0f96d00f' }
  let(:recording) do
    provider = NewfoundlandLabradorOnline::Meetings::VideoProvider::EscribeIsi
    meeting.recordings.destroy_all
    meeting.recordings.create!(provider: 'escribe_isi', provider_ref: ref, watch_url: provider.watch_url(ref),
                               embed_url: provider.embed_url(ref), live_status: 'past', match_method: 'source_link')
  end
  let(:page) { '<div data-client_id="stjohns" data-file_name="Encoder_Council Meeting_2026.mp4"></div>' }
  let(:vtt) { Rails.root.join('spec/fixtures/meetings/escribe.vtt').read }
  let(:vtt_url) { 'https://video.isilive.ca/stjohns/Encoder_Council%20Meeting_2026.mp4.vtt' }
  let(:responses) { { recording.embed_url => [200, page], vtt_url => [200, vtt] } }
  let(:requests) { [] }
  let(:fetcher) { ->(url) { (requests << url) && responses.fetch(url) } }

  before do
    configure_host_platform
    corner_brook_council
    import_meetings
    recording
    meeting.update!(starts_at: 3.days.ago)
  end

  def run(**) = described_class.new(apply: true, pause: 0, fetcher:, **).call

  it 'stores the captions beside the video, keeping repeated lines', :aggregate_failures do
    expect(run.counts).to eq(checked: 1, captions: 1, missing: 0, failed: 0)

    caption = recording.reload.caption
    expect(caption).to have_attributes(language: 'en', source: 'escribe_auto', automatic?: true)
    expect(caption.cues.pluck('text')).to eq(['Good afternoon, welcome to the meeting.', 'Aye.', 'Aye.'])
    expect(requests).to eq([recording.embed_url, vtt_url])
  end

  it 'reads older files that have no WEBVTT header' do
    responses[vtt_url] = [200, vtt.delete_prefix("WEBVTT\n\n")]

    expect(run.captions).to eq(1)
  end

  it 'writes nothing unless applying', :aggregate_failures do
    result = described_class.new(pause: 0, fetcher:).call

    expect(result.captions).to eq(1)
    expect(recording.reload).to have_attributes(fetched_at: nil, captions: [])
  end

  it 'tries a video without captions once in a backfill, and again while it is recent', :aggregate_failures do
    responses[vtt_url] = [404, 'not found']

    expect(run.counts).to include(missing: 1)
    expect(run.checked).to eq(0)
    recording.update!(fetched_at: 1.day.ago)
    expect(run(since: 30.days.ago).checked).to eq(1)
  end

  it 'leaves a failed recording to be tried again', :aggregate_failures do
    responses[recording.embed_url] = [503, '']

    expect(run.counts).to include(failed: 1, missing: 0)
    expect(recording.reload.fetched_at).to be_nil
  end

  it 'skips meetings that have not finished' do
    meeting.update!(starts_at: 1.hour.ago)

    expect(run.checked).to eq(0)
  end
end
# rubocop:enable RSpec/MultipleMemoizedHelpers
