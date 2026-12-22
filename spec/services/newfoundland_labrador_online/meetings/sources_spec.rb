# frozen_string_literal: true

require 'rails_helper'

# rubocop:disable-next RSpec/DescribeClass, RSpec/ExampleLength
RSpec.describe 'Meeting sources' do
  include RequestSpecHelper

  let(:sources) { YAML.load_file(Rails.root.join('config/meetings/sources.yml')) }

  it 'gives every body a key, kind, name, icon and hex colour', :aggregate_failures do
    sources.each_value do |config|
      config.fetch('bodies').each do |type, body|
        expect(body.values_at('key', 'name', 'icon')).to all(be_present), type
        expect(body['kind']).to be_in(%w[council committee]), type
        expect(body['color']).to match(/\A#\h{6}\z/), type
      end
    end
  end

  it "reads St. John's cancellations from the meeting type as well as the name", :aggregate_failures do
    row = { 'ID' => 'a', 'MeetingName' => 'Committee of the Whole', 'StartDate' => '2025/09/02 09:30:00',
            'MeetingType' => 'Committee of the Whole - CANCELLED' }
    body = JSON.generate(d: [row, row.merge('MeetingType' => 'Committee of the Whole')])
    statuses = NewfoundlandLabradorOnline::Meetings::EscribeSource.new(sources.fetch('stjohns')).parse(body)

    expect(statuses.pluck(:status)).to contain_exactly('cancelled', 'scheduled')
  end

  it "never attaches a video to another council's meeting on the same date", :aggregate_failures do
    configure_host_platform
    province = BetterTogether::Geography::State.find_by!(iso_code: 'CA-NL')
    create(:geography_settlement, identifier: 'st-john-s', name: "St. John's", state: province)
    corner_brook_council
    import_meetings
    ours = NewfoundlandLabradorOnline::Meeting.find_by!(source_id: '11111111-aaaa-4aaa-8aaa-000000000001')
    ours.dup.tap { |other| other.assign_attributes(source: 'stjohns', source_id: 'other', event: nil) }.save!

    result = NewfoundlandLabradorOnline::Meetings::RecordingAttacher.new(
      video_id: 'abc123xyz00', metadata: {},
      selector: { date: ours.starts_at.in_time_zone('America/St_Johns').to_date.iso8601, body_key: ours.body_key }
    ).call

    expect(result.error).to be_nil
    expect(result.meeting).to eq(ours)
  end
end
