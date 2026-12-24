# frozen_string_literal: true

require 'rails_helper'

# .bundler-audit.yml accepts a css_parser advisory because user-written styles never reach the mail CSS inliner.
# If this fails, remove that exception or strip the styles again.
RSpec.describe 'User-written styles in rich text' do # rubocop:disable RSpec/DescribeClass
  def rendered(html)
    text = ActionText::RichText.new(body: html, name: 'description')
    ApplicationController.render(inline: '<%= @text %>', assigns: { text: })
  end

  it 'drops style attributes and style elements', :aggregate_failures do
    out = rendered(%(<p style="color: red">one</p><table style="color: red"></table><style>p {}</style>))

    expect(out).to include('one')
    expect(out).not_to include('style=')
    expect(out).not_to include('<style')
  end
end
