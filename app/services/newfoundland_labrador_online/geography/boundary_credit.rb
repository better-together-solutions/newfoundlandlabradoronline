# frozen_string_literal: true

module NewfoundlandLabradorOnline
  module Geography
    # Community Engine credits OpenStreetMap boundaries (`for_space`). This adds the province's other sources: district
    # versions (authority, source URL, licence) and ward boundaries from a municipal open data portal.
    class BoundaryCredit < BetterTogether::Geography::BoundaryCredit
      def self.for_version(version)
        return unless version&.authority.present?

        Credit.new(attribution: version.authority, attribution_url: version.source_url, licence: version.license)
      end

      def self.for_seat_boundary(boundary)
        return unless boundary&.authority.present?

        url = boundary.portal_url || boundary.source_url
        Credit.new(attribution: "Boundary: #{boundary.authority}", attribution_url: url, licence: boundary.license)
      end
    end
  end
end
