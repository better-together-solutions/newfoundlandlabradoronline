# frozen_string_literal: true

module NewfoundlandLabradorOnline
  # API attributes for locatable records (see LocatableModels) whose CE resource lacks them (posts):
  # `settlement_identifier` and the write-only `address_data` (CE's Geography::Locatable::AddressData).
  module LocatableResource
    FIELDS = %i[settlement_identifier address_data].freeze

    def self.prepended(base)
      base.attributes :settlement_identifier unless base._attributes.key?(:settlement_identifier)
      base.attributes :address_data unless base._attributes.key?(:address_data)
      base.singleton_class.prepend(ClassMethods)
    end

    def fetchable_fields
      super - %i[address_data]
    end

    # Adds the attributes to the create and update field lists of the resource it is prepended to.
    module ClassMethods
      def creatable_fields(context)
        (super + FIELDS).uniq
      end

      def updatable_fields(context)
        (super + FIELDS).uniq
      end
    end
  end
end
