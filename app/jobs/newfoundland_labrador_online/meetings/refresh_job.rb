# frozen_string_literal: true

module NewfoundlandLabradorOnline
  module Meetings
    # Re-reads each source in config/meetings/sources.yml so rescheduled, new and passed meetings stay current.
    # Runs daily from config/sidekiq_scheduler.yml. The import is idempotent and leaves unchanged meetings alone.
    class RefreshJob < ApplicationJob
      LOOKBACK = 60.days
      LOOKAHEAD = 1.year

      queue_as :maintenance

      def perform
        sources.each { |key, config| refresh(key, config) if config['adapter'] == 'escribe' }
      end

      private

      def sources = YAML.load_file(Rails.root.join('config/meetings/sources.yml'))

      def refresh(key, config)
        today = Time.zone.today
        meetings = EscribeSource.new(config).fetch(from: today - LOOKBACK, to: today + LOOKAHEAD)
        result = Importer.new(source_key: key, config:, meetings:, apply: true).call
        log(key, result)
      end

      def log(key, result)
        if result.missing_bodies.any?
          Rails.logger.warn("[meetings] #{key}: no council for #{result.missing_bodies.join(', ')}")
        else
          Rails.logger.info("[meetings] #{key}: #{result.counts.map { |name, count| "#{name}=#{count}" }.join(' ')}")
        end
      end
    end
  end
end
