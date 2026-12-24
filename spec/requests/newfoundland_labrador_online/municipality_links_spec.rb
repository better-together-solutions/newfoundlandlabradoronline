# frozen_string_literal: true

require 'rails_helper'

# Municipality pages open in every site language, and link to the settlement page without a mangled address.
RSpec.describe 'Municipality page links', type: :request do
  include RequestSpecHelper

  let(:dir) { Dir.mktmpdir }
  let(:province) { BetterTogether::Geography::State.find_by!(iso_code: 'CA-NL') }
  let(:packet) { JSON.parse(NewfoundlandLabradorOnline::Civic::MunicipalRosterLoader::DEFAULT_PATH.read) }

  before do
    configure_host_platform.update!(privacy: 'public')
    create(:geography_settlement, identifier: 'town-0', name: 'Town Zero', state: province)
    council = packet['councils'].first.merge('settlement' => 'town-0', 'statcan_csd' => '9000000', 'officials' => [])
    path = Pathname.new(dir).join('councils.json')
    path.write(packet.merge('councils' => [council]).to_json)
    NewfoundlandLabradorOnline::Civic::MunicipalRosterLoader.new(path:, apply: true).call
  end

  after { FileUtils.remove_entry(dir) }

  %i[en fr es uk].each do |locale|
    it "opens the municipality and meetings pages in #{locale}", :aggregate_failures do
      get "/#{locale}/e/municipalities/nl/town-0"
      expect(response).to have_http_status(:ok)

      get "/#{locale}/e/municipalities/nl/town-0/meetings"
      expect(response).to have_http_status(:ok)
    end
  end

  it 'links the settlement page', :aggregate_failures do
    get '/fr/e/municipalities/nl/town-0'
    link = Nokogiri::HTML(response.body).at_css('#municipality-settlement-link')

    expect(link['href']).to eq('/fr/g/settlements/town-0')
  end

  it 'still answers 404 for an unknown municipality' do
    get '/fr/e/municipalities/nl/nowhere'

    expect(response).to have_http_status(:not_found)
  end

  it 'opens a district page in another language, and links its settlements cleanly', :aggregate_failures do
    geojson = Rails.root.join('spec/fixtures/nl_regions/two_districts.geojson')
    NewfoundlandLabradorOnline::Geography::ProvincialDistrictLoader.new(path: geojson).call

    get '/fr/e/districts/provincial/nl/nl-ped-corner-brook'

    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include('.locale=')
  end

  it 'opens an election page in another language' do # rubocop:disable RSpec/ExampleLength
    elections = JSON.parse(NewfoundlandLabradorOnline::Civic::MunicipalElectionLoader::DEFAULT_PATH.read)
    election = elections['elections'].first.merge('settlement' => 'town-0')
    path = Pathname.new(dir).join('elections.json')
    path.write(elections.merge('elections' => [election]).to_json)
    NewfoundlandLabradorOnline::Civic::MunicipalElectionLoader.new(path:, apply: true).call

    get "/fr/e/elections/municipal/nl/town-0/#{election['date'].to_s[0, 4].presence || election['year']}"

    expect(response).to have_http_status(:ok)
  end
end
