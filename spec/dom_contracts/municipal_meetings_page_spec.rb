# frozen_string_literal: true

require 'rails_helper'

# rubocop:disable RSpec/ExampleLength
# Stable identifiers for the council meetings tab of a municipality page and for the council host chip.
RSpec.describe 'Municipal meetings page', type: :request do
  include RequestSpecHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:locale) { I18n.default_locale }
  let(:meeting) { NewfoundlandLabradorOnline::Meeting.find_by!(source_id: '11111111-aaaa-4aaa-8aaa-000000000001') }

  # The fixture meetings are dated autumn 2026; freeze the clock so the upcoming-events list never rots.
  around { |example| travel_to(Time.zone.parse('2026-10-01 12:00')) { example.run } }

  before do
    configure_host_platform.update!(privacy: 'public')
    corner_brook_council
    import_meetings
  end

  it 'lists one timeline with a toggle per meeting type, all on', :aggregate_failures do
    get "/#{locale}/e/municipalities/nl/corner-brook/meetings"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('id="municipality-meetings-page"', 'id="municipality-tabs"',
                                     'id="council-meetings"',
                                     'id="meeting-filters"', 'id="meetings-timeline"', 'id="meetings-source"',
                                     "id=\"#{ActionView::RecordIdentifier.dom_id(meeting)}\"")
    filters = Nokogiri::HTML(response.body).at_css('#meeting-filters').to_html # layout controls also use aria-pressed
    expect(filters.scan('aria-pressed="true"').size).to eq(2)
    expect(filters).not_to include('aria-pressed="false"')
    expect(response.body).to include('id="meeting-filter-meeting-regular"',
                                     'id="meeting-filter-meeting-committee_of_the_whole"')
  end

  it 'links documents out to the portal and marks cancelled meetings', :aggregate_failures do
    get "/#{locale}/e/municipalities/nl/corner-brook/meetings"

    expect(response.body).to include('https://pub-example.escribemeetings.com/FileStream.ashx?DocumentId=103',
                                     'meeting-cancelled')
    expect(response.body).not_to include('/rails/active_storage')
  end

  it 'badges only meetings still to come, whatever status the last import stored', :aggregate_failures do
    row = "##{ActionView::RecordIdentifier.dom_id(meeting)}"
    get "/#{locale}/e/municipalities/nl/corner-brook/meetings"
    expect(Nokogiri::HTML(response.body).at_css("#{row} .meeting-upcoming")).to be_present

    travel_to(Time.zone.parse('2026-11-30 12:00'))
    get "/#{locale}/e/municipalities/nl/corner-brook/meetings"

    expect(meeting.status).to eq('scheduled')
    expect(Nokogiri::HTML(response.body).css('.meeting-upcoming')).to be_empty
  end

  it 'offers a year filter once there is more than one year of meetings', :aggregate_failures do
    path = "/#{locale}/e/municipalities/nl/corner-brook/meetings"
    get path
    expect(Nokogiri::HTML(response.body).at_css('#meeting-years')).to be_nil

    meeting.update!(starts_at: Time.zone.parse('2021-03-01 19:00'))
    row = "##{ActionView::RecordIdentifier.dom_id(meeting)}"
    { nil => false, '2021' => true, 'all' => true, '1999' => false }.each do |year, listed|
      get path, params: { year: }.compact
      page = Nokogiri::HTML(response.body)
      expect(page.at_css('#meeting-years')).to be_present
      expect(page.at_css(row).present?).to be(listed), "year=#{year.inspect}"
    end
  end

  it 'marks all years as current when nothing is recent enough for the default view', :aggregate_failures do
    meeting.update!(starts_at: Time.zone.parse('2021-03-01 19:00'))
    travel_to(Time.zone.parse('2029-01-01 12:00'))
    get "/#{locale}/e/municipalities/nl/corner-brook/meetings"

    page = Nokogiri::HTML(response.body)
    expect(page.at_css('#meeting-year-all')['aria-current']).to eq('page')
    expect(page.css('.meeting-row').size).to eq(NewfoundlandLabradorOnline::Meeting.count)
  end

  it 'shows the meetings tab on the municipality overview' do
    get "/#{locale}/e/municipalities/nl/corner-brook"

    expect(response.body).to include('id="municipality-tab-overview"', 'id="municipality-tab-meetings"')
  end

  it 'links the council host chip on event lists to the municipality page, not the community page',
     :aggregate_failures do
    get better_together.events_path(locale:)

    links = Nokogiri::HTML(response.body).css('.event-host a').pluck('href')
    expect(links).to all(eq("/#{locale}/e/municipalities/nl/corner-brook"))
    expect(links).not_to be_empty
  end

  it 'shows the municipality card, linked to the municipality page, as host on the event page', :aggregate_failures do
    get better_together.event_path(meeting.event, locale:)

    hosts_id = ActionView::RecordIdentifier.dom_id(meeting.event, :event_hosts)
    card = Nokogiri::HTML(response.body).at_css("##{hosts_id} .municipality-host-card")
    expect(card).to be_present
    expect(card.at_css('a')['href']).to eq("/#{locale}/e/municipalities/nl/corner-brook")
  end
end
# rubocop:enable RSpec/ExampleLength
