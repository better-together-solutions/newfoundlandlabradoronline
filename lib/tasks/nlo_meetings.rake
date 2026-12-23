# frozen_string_literal: true

namespace :nlo do
  namespace :meetings do
    desc 'Import public meetings (SOURCE=cornerbrook); dry run unless APPLY=1; FROM= TO= dates'
    task import: :environment do
      key = ENV.fetch('SOURCE')
      config = YAML.load_file(Rails.root.join('config/meetings/sources.yml')).fetch(key)
      source = NewfoundlandLabradorOnline::Meetings::EscribeSource.new(config)
      from = Date.parse(ENV['FROM'] || "#{config.fetch('first_year')}-01-01")
      to = Date.parse(ENV['TO'] || "#{Time.zone.today.year + 1}-12-31")
      meetings = source.fetch(from:, to:)
      apply = ENV['APPLY'] == '1'
      result = NewfoundlandLabradorOnline::Meetings::Importer.new(source_key: key, config:, meetings:, apply:).call
      puts "#{apply ? 'Applied' : 'Dry run'}: fetched=#{meetings.size} #{result.counts.map do |k, v|
        "#{k}=#{v}"
      end.join(' ')}"
      puts "Missing council: #{result.missing_bodies.join(', ')}" if result.missing_bodies.any?
    end

    desc 'Apply recording metadata and captions (METADATA=tmp/recordings.json); dry run unless APPLY=1'
    task enrich: :environment do
      metadata = JSON.parse(Rails.root.join(ENV.fetch('METADATA')).read)
      apply = ENV['APPLY'] == '1'
      result = NewfoundlandLabradorOnline::Meetings::RecordingEnricher.new(metadata:, apply:).call
      puts "#{apply ? 'Applied' : 'Dry run'}: #{result.counts.map { |k, v| "#{k}=#{v}" }.join(' ')}"
      puts "No recording for: #{result.unmatched.join(', ')}" if result.unmatched.any?
    end
  end
end

namespace :nlo do
  namespace :meetings do
    desc 'Link recordings from video links already stored on meetings (SOURCE=stjohns); dry run unless APPLY=1'
    task link_recordings: :environment do
      apply = ENV['APPLY'] == '1'
      count = NewfoundlandLabradorOnline::Meetings::RecordingSync.link_stored(source: ENV.fetch('SOURCE'), apply:)
      puts "#{apply ? 'Applied' : 'Dry run'}: meetings_with_video=#{count}"
    end
  end
end
