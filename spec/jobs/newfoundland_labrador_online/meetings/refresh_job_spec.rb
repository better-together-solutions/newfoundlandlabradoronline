# frozen_string_literal: true

require 'rails_helper'

RSpec.describe NewfoundlandLabradorOnline::Meetings::RefreshJob, type: :job do
  include RequestSpecHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:source) { instance_double(NewfoundlandLabradorOnline::Meetings::EscribeSource, fetch: fixture_meetings) }

  around { |example| travel_to(Time.zone.parse('2026-10-01 12:00')) { example.run } }

  before do
    configure_host_platform
    corner_brook_council
    meetings = fixture_meetings
    allow(NewfoundlandLabradorOnline::Meetings::EscribeSource).to receive(:new).and_return(source)
    allow(source).to receive(:fetch).and_return(meetings)
  end

  it 'imports recent and coming meetings from each source', :aggregate_failures do
    expect { described_class.perform_now }.to change(NewfoundlandLabradorOnline::Meeting, :count).from(0).to(3)
    expect(source).to have_received(:fetch).with(from: Date.new(2026, 8, 2), to: Date.new(2027, 10, 1)).twice
  end

  it 'is scheduled daily with a job that exists', :aggregate_failures do
    entry = YAML.load_file(Rails.root.join('config/sidekiq_scheduler.yml'))
                .fetch('newfoundland_labrador_online:meetings:refresh_daily')

    expect(entry['class'].constantize).to eq(described_class)
    expect(entry['queue']).to eq('maintenance')
  end
end
