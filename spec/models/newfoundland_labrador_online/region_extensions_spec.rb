# frozen_string_literal: true

require 'rails_helper'

# The host's use of CE's region versions, and its own region identifiers.
RSpec.describe NewfoundlandLabradorOnline::Region do
  include RequestSpecHelper

  before { configure_host_platform }

  let(:region) { create(:geography_region) }

  it 'shares CE version history with district subtypes', :aggregate_failures do
    district = create(:geography_region).becomes!(NewfoundlandLabradorOnline::ProvincialElectoralDistrict)
    district.save!
    version = district.versions.create!(name: 'New', valid_from: '2015-11-30', authority: 'Test')

    expect(version.place_type).to eq('BetterTogether::Geography::Region')
    expect(district.reload.current_version).to eq(version)
  end

  it 'keeps identifiers unique per scheme and value', :aggregate_failures do
    region.identifiers.create!(scheme: 'wikidata', value: 'Q1')
    other = create(:geography_region)

    expect(other.identifiers.build(scheme: 'wikidata', value: 'Q1')).not_to be_valid
    expect(region.identifiers.build(scheme: 'nope', value: 'x')).not_to be_valid
    expect(BetterTogether::Geography::Region.with_identifier('wikidata', 'Q1')).to eq(region)
  end
end
