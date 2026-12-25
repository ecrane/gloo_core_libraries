# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# A link to the web: [link]. Clicked, it opens its url in the browser;
# there's no script (Design Q8: buttons do things in the app, links go
# to the web). For something in the app that looks like a link, use a
# [button] with look : link.
#   text    what's shown; blank shows the url
#   url     the page to open
#   style   a text style (see [label]); its align places the link in a
#           vertical panel
#
# `tell … to click` opens the url the same way, from a script.
#

class DesktopLink < Gloo::Core::Obj

  include DesktopControl
  include DesktopErrors

  KEYWORD = 'link'.freeze
  KEYWORD_SHORT = 'link'.freeze
  TEXT = 'text'.freeze
  URL = 'url'.freeze

  # The settings followed while the window is open.
  FOLLOWED = [ TEXT, URL, DesktopStyle::STYLE ].freeze
  BOUND = URL

  NOT_OPEN_ERR = "Could not click %s: its window isn't open.".freeze
  NO_URL_ERR = 'Could not open %s: it has no url.'.freeze
  NOT_OPENED_ERR = "Could not open %s: the browser didn't open '%s'.".freeze

  #
  # The name of the object type.
  #
  def self.typename
    return KEYWORD
  end

  #
  # The short name of the object type.
  #
  def self.short_typename
    return KEYWORD_SHORT
  end

  #
  # The page to open: the url child's value.
  #
  def url_value
    return find_child_value( URL ).to_s.strip
  end

  #
  # What's shown: the text child, or the url.
  #
  def text_value
    text = find_child_value( TEXT ).to_s
    return text.empty? ? url_value : text
  end


  # ---------------------------------------------------------------------
  #    Children
  # ---------------------------------------------------------------------

  #
  # Does this object have children to add when it's created
  # (with create, not when a file is loaded)?
  #
  def add_children_on_create?
    return true
  end

  #
  # Add the default children.
  #
  def add_default_children
    fac = @engine.factory
    fac.create_string TEXT, '', self
    fac.create_string URL, '', self
  end


  # ---------------------------------------------------------------------
  #    Messages
  # ---------------------------------------------------------------------

  #
  # Get a list of message names that this object receives.
  #
  def self.messages
    return super + CONTROL_MESSAGES + %w[click]
  end

  #
  # Click the link, as a person would: the browser opens its url. An
  # error if its window isn't open.
  #
  def msg_click
    return failed( format( NOT_OPEN_ERR, pn ) ) unless @view
    return failed( format( HIDDEN_ERR, pn ) ) unless shown?

    @view.click
  end

  #
  # Open the url in the browser (a click, from the view). An error if
  # there's no url, or the browser couldn't be opened.
  #
  def open_url
    url = url_value
    return failed( format( NO_URL_ERR, pn ) ) if url.empty?

    desktop = DesktopApp.running( @engine )
    return if desktop&.backend&.open_url( url )

    failed format( NOT_OPENED_ERR, pn, url )
  end


  # ---------------------------------------------------------------------
  #    The view
  # ---------------------------------------------------------------------

  #
  # The link's settings, as the backend wants them.
  #
  def view_settings
    return {
      text: text_value,
      url: url_value,
      style: DesktopStyle.for( @engine, self ),
      visible: visible?,
      stretch: stretch?
    }
  end

  #
  # Add the link to the window's view. A click opens the url.
  #
  def make_view( window_view, parent )
    return window_view.add_link( parent, view_settings ) { open_url }
  end


  # ---------------------------------------------------------------------
  #    Object Documentation
  # ---------------------------------------------------------------------

  #
  # Get the object's documentation data.
  #
  def self.doc_data
    {
      :name => KEYWORD,
      :shortcut => KEYWORD_SHORT,
      :description => 'A link to a web page, in a panel\'s elements. Clicked, it opens its url in the browser.',
      :children => [
        '{text} (string) — what\'s shown. Blank shows the url.',
        '{url} (string) — the page to open.',
        '{style} (alias) — a text style (see the label object). Its align places the link in a vertical panel.',
        '{visible} (boolean) — shown or hidden; a hidden control takes no space. Missing means shown.',
        '{stretch} (boolean) — take the leftover space in its panel.'
      ],
      :messages => [
        'hide — Hide it (sets visible).',
        'show — Show it again.',
        'click — Click the link, as a person would: the browser opens its url.'
      ],
      :errors => [
        'Could not click {link}: it is hidden. (It, or a panel it is in, is hidden.)',
        "Could not click {link}: its window isn't open.",
        'Could not open {link}: it has no url.',
        "Could not open {link}: the browser didn't open '{url}'."
      ],
      :notes => 'A link has no script: it goes to the web. For something in the app that looks like a link, ' \
                'use a button with look : link. While the window is open, a change to text or url shows at once.',
      :examples => <<~EXAMPLES.strip
        site [link] :
          text [string] : Ruby's home page
          url [string] : https://www.ruby-lang.org
      EXAMPLES
    }
  end

end
