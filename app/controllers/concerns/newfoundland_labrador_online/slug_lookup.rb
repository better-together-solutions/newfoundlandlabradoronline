# frozen_string_literal: true

module NewfoundlandLabradorOnline
  # Finds a record by its slug in any language, the current one first. Records seeded in English have no slug
  # translation in the other site languages, where `friendly.find` alone is a 404.
  module SlugLookup
    extend ActiveSupport::Concern

    private

    def find_by_slug!(scope, slug)
      matches = Mobility::Backends::ActiveRecord::KeyValue::StringTranslation
                .where(translatable_type: scope.klass.base_class.name, key: 'slug', value: slug,
                       translatable_id: scope.reorder(nil).select(:id))
                .to_a
      match = matches.find { |translation| translation.locale == I18n.locale.to_s } || matches.first
      match ? scope.find(match.translatable_id) : scope.friendly.find(slug)
    end
  end
end
