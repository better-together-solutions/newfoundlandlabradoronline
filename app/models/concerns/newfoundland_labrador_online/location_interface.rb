# frozen_string_literal: true

module NewfoundlandLabradorOnline
  # The location interface shared by every locatable record (see LocatableModels): CE's `settlement_identifier` and
  # `address_data` inputs, `located_in` scope and effective location, plus the typed map pin. It assumes `location`
  # is a has_one LocatableLocation.
  # Models that already have CE's Locatable::One (events) include only this; others include Locatable.
  module LocationInterface
    extend ActiveSupport::Concern

    include BetterTogether::Geography::Locatable::AddressData
    include BetterTogether::Geography::Locatable::LocatedIn

    # The map point for the record's own location when it has coordinates (an address or building with a geocoded
    # space), as an array of zero or one, in the shape CE's maps use plus type, color and icon for typed pins. Names
    # are user supplied, so they are HTML escaped. Separate from #leaflet_points so a model that already defines it
    # (a community's building points) is left alone.
    def located_leaflet_point
      point = location&.location&.to_leaflet_point
      return [] unless point

      link = located_link
      [point.merge(label: link, popup_html: "#{link}<br>#{ERB::Util.html_escape(location.display_name)}",
                   **located_map_style)]
    end

    def located_link
      "<a href='#{located_url}' class='text-decoration-none'><strong>#{ERB::Util.html_escape(to_s)}</strong></a>"
    end

    def located_map_style
      style = LocatableModels.map_style(self.class.base_class)
      { type: self.class.base_class.name, color: style[:color], icon: style[:icon] }
    end

    def located_url
      BetterTogether::Engine.routes.url_helpers.polymorphic_path(self, locale: I18n.locale)
    rescue NoMethodError
      Rails.application.routes.url_helpers.polymorphic_path(self, locale: I18n.locale)
    end

    private :located_url, :located_link, :located_map_style
  end
end
