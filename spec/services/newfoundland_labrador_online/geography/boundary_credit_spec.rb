# frozen_string_literal: true

require 'rails_helper'

RSpec.describe NewfoundlandLabradorOnline::Geography::BoundaryCredit do
  let(:polygon) do
    RGeo::Geographic.spherical_factory(srid: 4326).parse_wkt('MULTIPOLYGON(((0 0,0 1,1 1,1 0,0 0)))')
  end

  def space_with(source, boundary: polygon)
    BetterTogether::Geography::Space.new(boundary:, metadata: { 'boundary_source' => source }.compact)
  end

  describe '.for_seat_boundary' do
    let(:boundary) do
      NewfoundlandLabradorOnline::SeatBoundary.new(authority: "City of St. John's", source_url: 'https://example.test/2',
                                                   portal_url: 'https://example.test')
    end

    it 'credits the authority and links the download portal', :aggregate_failures do
      credit = described_class.for_seat_boundary(boundary)

      expect(credit.to_h).to eq(attribution: "Boundary: City of St. John's", attribution_url: 'https://example.test')
      expect(described_class.for_seat_boundary(nil)).to be_nil
    end
  end

  describe '.for_version' do
    let(:version) do
      NewfoundlandLabradorOnline::RegionVersion.new(authority: 'Electoral Boundaries Commission',
                                                    source_url: 'https://example.test/361',
                                                    license: 'Open Government Licence')
    end

    it 'credits a district version as one linked line' do
      expect(described_class.for_version(version).to_h)
        .to eq(attribution: 'Electoral Boundaries Commission (Open Government Licence)',
               attribution_url: 'https://example.test/361')
    end

    it 'credits nothing without a version or an authority' do
      expect([described_class.for_version(nil), described_class.for_version(NewfoundlandLabradorOnline::RegionVersion.new)])
        .to all(be_nil)
    end
  end

  # The cases are Community Engine's to test; this guards the inheritance the settlement map relies on.
  describe '.for_space' do
    it 'keeps the OpenStreetMap credit from Community Engine' do
      credit = described_class.for_space(space_with({ 'osm_type' => 'relation', 'osm_id' => 1_234 }))

      expect(credit.to_h).to eq(attribution: 'Boundary: OpenStreetMap (ODbL)',
                                attribution_url: 'https://www.openstreetmap.org/relation/1234')
    end
  end
end
