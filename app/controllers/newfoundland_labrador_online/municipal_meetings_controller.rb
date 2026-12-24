# frozen_string_literal: true

module NewfoundlandLabradorOnline
  # The council's meetings for one municipality: a timeline with a filter per kind of meeting.
  class MunicipalMeetingsController < ApplicationController
    include NewfoundlandLabradorOnline::ProvinceScoped
    include NewfoundlandLabradorOnline::SlugLookup

    helper NewfoundlandLabradorOnline::MunicipalitiesHelper

    before_action :load_municipality

    def index
      @years = meeting_years
      @year = selected_year
      @meetings = council_meetings
      @categories = @meetings.filter_map(&:category).uniq.sort_by { |category| category.name.to_s }
      @transcribed_ids = transcribed_recording_ids(@meetings)
    end

    def show
      @meeting = council_meeting
      @recording = @meeting.recordings.min_by(&:created_at)
      @caption = @recording&.caption
    end

    # The captions as a plain text download, one line per cue with its start time.
    def transcript
      caption = council_meeting.recordings.filter_map(&:caption).first
      raise ActiveRecord::RecordNotFound unless caption

      send_data caption.transcript_text, type: 'text/plain; charset=utf-8', disposition: 'attachment',
                                         filename: "council-meeting-#{params[:meeting_id]}.txt"
    end

    private

    def load_municipality
      settlement = find_by_slug!(BetterTogether::Geography::Settlement.all, params[:id])
      @municipality = NewfoundlandLabradorOnline::Civic::Municipality.for(settlement)
      raise ActiveRecord::RecordNotFound unless @municipality && settlement.state_id == @province.id

      authorize :municipality, :show?, policy_class: NewfoundlandLabradorOnline::MunicipalityPolicy
    end

    def council_meeting
      Meeting.where(body: @municipality.council).includes(:documents, recordings: :captions, event: :categories)
             .find(params[:meeting_id])
    end

    def meeting_years
      council_scope.pluck(:starts_at)
                   .map { |time| time.in_time_zone(Meetings::RecordingAttacher::ZONE).year }.uniq.sort.reverse
    end

    # nil is the default view (the last year and everything upcoming), 'all' is everything. A council with nothing
    # that recent gets everything, so the year links show what is on the page.
    def selected_year
      return 'all' if params[:year] == 'all'

      @years.find { |year| year.to_s == params[:year] } || ('all' unless recent(council_scope).exists?)
    end

    def council_scope = Meeting.where(body: @municipality.council)
    def recent(scope) = scope.where(starts_at: 1.year.ago..)

    def within_year(scope)
      case @year
      when 'all' then scope
      when Integer then scope.where(starts_at: Time.find_zone!(Meetings::RecordingAttacher::ZONE).local(@year).all_year)
      else recent(scope)
      end
    end

    # Ids only: loading every transcript to label the list would read tens of megabytes.
    def transcribed_recording_ids(meetings)
      RecordingCaption.where(recording_id: meetings.flat_map(&:recordings).map(&:id)).pluck(:recording_id).to_set
    end

    # Events, their slugs and categories are preloaded so the query count stays flat as meetings are added.
    def council_meetings
      scope = within_year(council_scope)
      scope.newest_first
           .includes(:documents, :recordings, event: [:string_translations, { categories: :string_translations }]).to_a
    end
  end
end
