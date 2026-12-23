# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Newfoundland and Labrador settlement vocabularies' do # rubocop:disable RSpec/DescribeClass
  include RequestSpecHelper

  before { configure_host_platform }

  let(:settlement) { create(:geography_settlement) }

  it 'accepts a local service district, which is not incorporated', :aggregate_failures do
    status = settlement.statuses.create!(municipal_status: 'local_service_district', authority: 'Test')

    expect(settlement.current_status).to eq(status)
    expect(status).not_to be_incorporated
  end

  it 'finds a settlement by its Statistics Canada code' do
    settlement.identifiers.create!(scheme: 'statcan_csd', value: '1005018')

    expect(BetterTogether::Geography::Settlement.with_identifier('statcan_csd', '1005018')).to eq(settlement)
  end
end
