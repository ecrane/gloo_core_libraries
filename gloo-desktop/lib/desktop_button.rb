# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# A button: [button]. Clicked, it runs on_click. `tell greet to click`
# clicks it from a script (or a test) the same way. With look : link it
# looks like a link (link colour, hand cursor) but is still a button:
# it does something in the app. A link to the web is a [link].
#

class DesktopButton < Gloo::Core::Obj

  include DesktopScript
  include DesktopControl
  include DesktopErrors

  KEYWORD = 'button'.freeze
  KEYWORD_SHORT = 'btn'.freeze
  LABEL = 'label'.freeze
  ON_CLICK = 'on_click'.freeze
  LOOK = 'look'.freeze
  LOOKS = %w[button link].freeze
  DEFAULT = 'default'.freeze

  # The settings followed while the window is open.
  FOLLOWED = [ LABEL, ENABLED, DesktopStyle::STYLE ].freeze

  NOT_OPEN_ERR = "Could not click %s: its window isn't open.".freeze
  DISABLED_ERR = 'Could not click %s: it is disabled.'.freeze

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
  # The button's label: the label child, or the button's name.
  #
  def label_value
    label = find_child_value( LABEL ).to_s
    return label.empty? ? name : label
  end

  #
  # How the button looks: button (the default) or link.
  #
  def look_value
    return choice_setting( LOOK, LOOKS, 'button' )
  end

  #
  # Is it the window's default button, the one Enter clicks when the
  # focused control doesn't use Enter itself? Never one that looks like
  # a link.
  #
  def default?
    return find_child_value( DEFAULT ) == true && look_value == 'button'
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
    fac.create_string LABEL, '', self
    fac.create_script ON_CLICK, '', self
  end


  # ---------------------------------------------------------------------
  #    Messages
  # ---------------------------------------------------------------------

  #
  # Get a list of message names that this object receives.
  #
  def self.messages
    return super + CONTROL_MESSAGES + %w[click enable disable]
  end

  #
  # Click the button, as a person would: on_click runs. An error if its
  # window isn't open, or it's disabled (a person couldn't click it
  # either).
  #
  def msg_click
    return failed( format( NOT_OPEN_ERR, pn ) ) unless @view
    return failed( format( HIDDEN_ERR, pn ) ) unless shown?
    return failed( format( DISABLED_ERR, pn ) ) unless enabled? && panels_enabled?

    @view.click
  end

  #
  # Enable the button.
  #
  def msg_enable
    put_setting ENABLED, true
  end

  #
  # Disable the button: it can't be clicked.
  #
  def msg_disable
    put_setting ENABLED, false
  end


  # ---------------------------------------------------------------------
  #    The view
  # ---------------------------------------------------------------------

  #
  # The button's settings, as the backend wants them.
  #
  def view_settings
    return {
      label: label_value,
      look: look_value,
      default: default?,
      enabled: enabled?,
      style: DesktopStyle.for( @engine, self ),
      visible: visible?,
      stretch: stretch?
    }
  end

  #
  # Add the button to the window's view. A click finishes what was being
  # typed in the window, then runs on_click.
  #
  def make_view( window_view, parent )
    return window_view.add_button( parent, view_settings ) do
      own_window&.finish_entries
      run_desktop_script ON_CLICK
    end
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
      :description => 'A button in a window, in a panel\'s elements. Clicked, it runs on_click.',
      :children => [
        '{label} (string) — the text on the button. Blank means the button\'s name.',
        '{look} (string) — button (the default), or link: shown as a link (link colour, hand cursor), still running on_click.',
        '{on_click} (script) — run when the button is clicked.',
        '{default} (boolean) — the window\'s default button: Enter clicks it, unless the control with the focus uses Enter itself (a field with on_submit, a multiline field). Missing means no; not for look : link.',
        '{enabled} (boolean) — can it be clicked? Missing means yes.',
        '{style} (alias) — a text style (see the label object). For a link-look button, its align places the link in a vertical panel.',
        '{visible} (boolean) — shown or hidden; a hidden control takes no space. Missing means shown.',
        '{stretch} (boolean) — take the leftover space in its panel.'
      ],
      :messages => [
        'hide — Hide it (sets visible).',
        'show — Show it again.',
        'click — Click the button, as a person would: on_click runs. For tests and scripts.',
        'disable — Disable the button, so it can\'t be clicked (sets enabled).',
        'enable — Enable it again.'
      ],
      :errors => [
        'Could not click {button}: it is hidden. (It, or a panel it is in, is hidden.)',
        "Could not click {button}: its window isn't open.",
        'Could not click {button}: it is disabled. (It, or a panel it is in, is disabled.)',
        'An error in on_click is reported with where it happened, and the window carries on.'
      ],
      :notes => 'While the window is open, a change to label or enabled shows at once; a change to look or default shows when the window next opens. ' \
              'A button does something in the app; to go to a web page, use a link.',
      :examples => <<~EXAMPLES.strip
        greet [button] :
          label [string] : Say hello
          on_click [script] :
            show 'hello'

        book [button] :
          label [string] : Kairos Rule
          look [string] : link
          on_click [script] :
            tell books.book to open book_path
      EXAMPLES
    }
  end

end
