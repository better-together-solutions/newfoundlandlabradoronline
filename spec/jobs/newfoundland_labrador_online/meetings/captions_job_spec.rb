# frozen_string_literal: true

require 'rails_helper'

RSpec.describe NewfoundlandLabradorOnline::Meetings::CaptionsJob do
  let(:importer) { instance_double(NewfoundlandLabradorOnline::Meetings::EscribeCaptions, call: result) }
  let(:result) { NewfoundlandLabradorOnline::Meetings::EscribeCaptions::Result.new(checked: 0) }

  it 'applies captions for recent meetings only, in a small batch', :aggregate_failures do
    allow(NewfoundlandLabradorOnline::Meetings::EscribeCaptions).to receive(:new).and_return(importer)

    described_class.perform_now

    expect(NewfoundlandLabradorOnline::Meetings::EscribeCaptions)
      .to have_received(:new).with(apply: true, limit: 25, since: be_within(1.minute).of(30.days.ago))
    expect(importer).to have_received(:call)
  end
end
