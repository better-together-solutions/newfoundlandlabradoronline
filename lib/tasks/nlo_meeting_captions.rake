# frozen_string_literal: true

namespace :nlo do
  namespace :meetings do
    desc 'Backfill eScribe captions; dry run unless APPLY=1; LIMIT= PAUSE= (seconds between requests)'
    task captions: :environment do
      apply = ENV['APPLY'] == '1'
      result = NewfoundlandLabradorOnline::Meetings::EscribeCaptions.new(
        apply:, limit: ENV['LIMIT']&.to_i, pause: Float(ENV.fetch('PAUSE', '1'))
      ).call
      puts "#{apply ? 'Applied' : 'Dry run'}: #{result.counts.map { |k, v| "#{k}=#{v}" }.join(' ')}"
    end
  end
end
