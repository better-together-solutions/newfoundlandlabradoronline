# frozen_string_literal: true

require 'rails_helper'

RSpec.describe NewfoundlandLabradorOnline::Civic::Writer do
  include RequestSpecHelper

  before { configure_host_platform }

  let(:person) { create(:better_together_person) }
  let(:council) { civic_community(NewfoundlandLabradorOnline::LegislatureCommunity) }
  let(:writer) { described_class.new }

  def load_office
    writer.hold_office(person:, community: council, role: 'legislature_member', from: Date.new(2025, 10, 14))
  end

  def offices_today = NewfoundlandLabradorOnline::Civic::Municipality.new(nil, council:).offices

  it 'records a new office as active', :aggregate_failures do
    expect(load_office).to be_active
    expect(offices_today.map(&:person)).to contain_exactly(person)
  end

  it 'leaves a suspension in place when the source is read again', :aggregate_failures do
    load_office.update!(status: 'suspended')

    expect(load_office).to be_suspended
    expect(offices_today).to be_empty
  end

  it 'does not reopen a membership someone ended', :aggregate_failures do
    load_office.update!(status: 'ended', ends_at: 1.day.ago)

    expect { load_office }.not_to change(BetterTogether::PersonCommunityMembership, :count)
    expect(load_office).to be_ended
    expect(offices_today).to be_empty
  end
end
