# frozen_string_literal: true

module NewfoundlandLabradorOnline
  # External identifiers and contests for BetterTogether::Geography::Region (host-side first cut). Its dated names and
  # boundaries are CE's Geography::PlaceVersion.
  module Region
    extend ActiveSupport::Concern

    included do
      has_many :identifiers, class_name: 'NewfoundlandLabradorOnline::RegionIdentifier', foreign_key: :region_id,
                             inverse_of: :region, dependent: :destroy
      has_many :contests, class_name: 'NewfoundlandLabradorOnline::ElectoralContest', foreign_key: :region_id,
                          inverse_of: :region, dependent: :destroy

      include BetterTogether::PrivatePrimaryCommunity
    end

    class_methods do
      def with_identifier(scheme, value)
        joins(:identifiers).find_by(region_identifiers: { scheme:, value: })
      end
    end

    def identifier_for(scheme)
      identifiers.find_by(scheme:)&.value
    end
  end
end
