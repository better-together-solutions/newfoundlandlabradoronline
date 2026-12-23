# frozen_string_literal: true

module NewfoundlandLabradorOnline
  # NLO's additions to CE's membership lifecycle: date lookups for past councils, mandates, community association
  # eligibility and cascading term ends. What counts as current is CE's rule (active status and inside its dates).
  module MembershipTimeBox
    extend ActiveSupport::Concern

    # Date lookups. held_on answers who held a role on a date: suspended and pending rows never count.
    module DateLookups
      def in_window(time)
        where(started_before(time)).where(not_ended_by(time))
      end

      def held_on(time)
        in_window(time).recorded
      end
    end

    prepended do
      singleton_class.prepend(DateLookups)
      attr_accessor :skip_eligibility

      has_one :mandate, class_name: 'NewfoundlandLabradorOnline::MembershipMandate', foreign_key: :membership_id,
                        inverse_of: :membership, dependent: :destroy, validate: true,
                        autosave: true
      # CE scopes the role to the community resource type; subtype roles carry the subtype name instead.
      belongs_to :role, -> { where(resource_type: BetterTogether::Resourceful.allowed_resource_classes) },
                 optional: true
      validate :role_fits_community

      # Terms that happened or are happening: active, or ended with the end date on record.
      scope :recorded, lambda {
        t = arel_table
        where(t[:status].eq('active').or(t[:status].eq('ended').and(t[:ends_at].not_eq(nil))))
      }
      scope :former, -> { recorded.where(arel_table[:ends_at].lteq(Time.current)) }
      scope :upcoming, -> { where(status: 'active').where(arel_table[:starts_at].gt(Time.current)) }

      validate :community_associations_allow_membership, on: :create
      after_commit :schedule_window_cache_expiry, :end_dependent_memberships
    end

    private

    def role_fits_community
      return if role.nil? || joinable.nil? || role.resource_type == 'BetterTogether::Community'
      return if role.resource_type == joinable.class.name

      errors.add(:role_id, :invalid, message: 'is not available for this type of community')
    end

    def community_associations_allow_membership
      return if skip_eligibility || !joinable.respond_to?(:eligibility_for) || member.nil?

      outcome = joinable.eligibility_for(member, on: starts_at || Time.current, invited: appointed_or_invited?)
      return if %i[member open invited].include?(outcome)

      errors.add(:base, "not eligible to join this community (#{outcome})")
    end

    def appointed_or_invited?
      return true if mandate && %w[appointed ex_officio].include?(mandate.kind)

      joinable.respond_to?(:invitations) &&
        joinable.invitations.where(invitee: member, status: %w[pending accepted]).exists?
    end

    def schedule_window_cache_expiry
      return unless saved_change_to_starts_at? || saved_change_to_ends_at?

      [starts_at, ends_at].compact.select(&:future?).each do |time|
        NewfoundlandLabradorOnline::ExpireMemberPermissionCacheJob.set(wait_until: time).perform_later(member_id)
      end
    end

    # Ending a membership ends dependent memberships in communities that cascade from it.
    def end_dependent_memberships
      return unless saved_change_to_ends_at? && ends_at && !remaining_in_source?

      joinable.cascading_associations.find_each do |association|
        dependents_of(association).find_each { |dependent| dependent.update!(ends_at:) }
      end
    end

    def dependents_of(association)
      t = self.class.arel_table
      association.target_community.person_community_memberships.where(member_id:)
                 .where(t[:ends_at].eq(nil).or(t[:ends_at].gt(ends_at)))
    end

    def remaining_in_source?
      self.class.where(member_id:, joinable_id:).where.not(id:).in_window(ends_at).exists?
    end

    def notify_member_of_creation_if_active
      super unless skip_notifications
    end

    def notify_member_of_activation
      super unless skip_notifications
    end

    def notify_member_of_role_update
      super unless skip_notifications
    end

    def notify_member_of_removal
      super unless skip_notifications
    end

    def schedule_notification_cleanup
      super unless skip_notifications
    end
  end
end
