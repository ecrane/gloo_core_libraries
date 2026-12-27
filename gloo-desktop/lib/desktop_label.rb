# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# A label: [label]. Text in a window, in a text style if it has one.
#

class DesktopLabel < Gloo::Core::Obj

  include DesktopControl

  KEYWORD = 'label'.freeze
  KEYWORD_SHORT = 'label'.freeze
  TEXT = 'text'.freeze
  WRAP = 'wrap'.freeze

  # The settings followed while the window is open.
  FOLLOWED = [ TEXT, WRAP, DesktopStyle::STYLE ].freeze
  BOUND = TEXT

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
  # The label's text: the text child's value.
  #
  def text_value
    return find_child_value( TEXT ).to_s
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
    @engine.factory.create_string TEXT, '', self
  end


  # ---------------------------------------------------------------------
  #    Messages
  # ---------------------------------------------------------------------

  #
  # Get a list of message names that this object receives.
  #
  def self.messages
    return super + CONTROL_MESSAGES
  end


  # ---------------------------------------------------------------------
  #    The view
  # ---------------------------------------------------------------------

  #
  # The label's settings, as the backend wants them.
  #
  def view_settings
    return {
      text: text_value,
      wrap: find_child_value( WRAP ) == true,
      style: DesktopStyle.for( @engine, self ),
      visible: visible?,
      stretch: stretch?
    }
  end

  #
  # Add the label to the window's view.
  #
  def make_view( window_view, parent )
    return window_view.add_label( parent, view_settings )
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
      :description => 'A label: text in a window, in a panel\'s elements.',
      :children => [
        '{text} (string) — the text shown.',
        '{wrap} (boolean) — wrap long text onto more lines, to fit the window\'s width. Missing means one line.',
        '{style} (alias) — a text style: a container with font, size, weight, italic, underline, color and align (see Notes).',
        '{visible} (boolean) — shown or hidden; a hidden control takes no space. Missing means shown.',
        '{stretch} (boolean) — take the leftover space in its panel.'
      ],
      :messages => [
        'hide — Hide the label (sets visible).',
        'show — Show it again.'
      ],
      :notes => 'A text style is a plain container, usually in the app\'s styles file, that labels and buttons point to with style [alias]. ' \
                'Its children: font (a typeface on this computer, like Georgia; a warning if it is not there), size (points), weight (light, normal, medium, semibold, bold, heavy), italic, underline (a link has one unless this is false), ' \
                'color (a name like gray or dark blue, or #rrggbb), align (left, center, right: the text within the label). ' \
                'Leave a setting out for normal system text. ' \
                'While the window is open, a change to text, wrap or visible shows at once; a change inside the style shows when the window next opens. ' \
                'Any of them can be an alias to another object (text [alias] : books.count): the label shows that object\'s value and follows it while the window is open, ' \
                'including when the alias is pointed somewhere new. One whose object is not found shows blank, with a warning.',
      :examples => <<~EXAMPLES.strip
        styles [can] :
          title [can] :
            size [int] : 16
            weight [string] : bold

        name [label] :
          text [string] : Scriptorium
          style [alias] : styles.title
      EXAMPLES
    }
  end

end
