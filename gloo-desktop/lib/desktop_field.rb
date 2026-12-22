# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# A field: [field]. A box to type text in, of one line or several
# (multiline). What's typed goes into value as it's typed.
#
# Enter in a one-line field runs on_submit; without one, it clicks the
# window's default button (default on [button]), if there is one. In a
# multiline field Enter is a new line.
#
# type and press_enter do what a person would, for tests and scripts.
#

class DesktopField < Gloo::Core::Obj

  include DesktopScript
  include DesktopControl
  include DesktopErrors
  include DesktopInput

  KEYWORD = 'field'.freeze
  KEYWORD_SHORT = 'field'.freeze
  MULTILINE = 'multiline'.freeze
  ON_SUBMIT = 'on_submit'.freeze

  # The settings followed while the window is open.
  FOLLOWED = [ VALUE, ENABLED ].freeze

  MULTILINE_SUBMIT_WARN = '%s: on_submit is not used in a multiline field, where Enter is a new line.'.freeze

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
  # Can the field hold several lines? Only if multiline is true.
  #
  def multiline?
    return find_child_value( MULTILINE ) == true
  end

  #
  # A multiline field is more than a line tall.
  #
  def tall?
    return multiline?
  end

  #
  # Does Enter run on_submit?
  #
  def submits?
    return !multiline? && !find_child( ON_SUBMIT ).nil?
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
    @engine.factory.create_string VALUE, '', self
  end


  # ---------------------------------------------------------------------
  #    Messages
  # ---------------------------------------------------------------------

  #
  # Get a list of message names that this object receives.
  #
  def self.messages
    return super + CONTROL_MESSAGES + INPUT_MESSAGES + %w[type press_enter]
  end

  #
  # Type text in the field, as a person would: it replaces what's there,
  # and on_change runs once (not at all if the text is the same).
  #
  def msg_type
    return unless params_given?( 1 )

    text, ok = param_value( 0 )
    return unless ok

    @view.type( text.to_s ) if can_act?( 'type into' )
  end

  #
  # Press Enter in the field, as a person would: on_submit runs, or the
  # window's default button is clicked. In a multiline field, a new line
  # at the end.
  #
  def msg_press_enter
    return unless can_act?( 'press enter in' )
    return @view.type( "#{shown_value}\n" ) if multiline?
    return @view.press_enter if submits?

    click_default_button
  end


  # ---------------------------------------------------------------------
  #    The view
  # ---------------------------------------------------------------------

  #
  # As the window starts to open: warn about an on_submit that can't
  # run.
  #
  def prepare
    @engine.warn format( MULTILINE_SUBMIT_WARN, pn ) if multiline? && find_child( ON_SUBMIT )
  end

  #
  # A person pressed Enter in a field that uses it: what was typed is
  # finished, and on_submit runs.
  #
  def view_submitted
    finish_entry
    run_desktop_script ON_SUBMIT
  end

  #
  # The field's settings, as the backend wants them.
  #
  def view_settings
    return {
      text: shown_value,
      multiline: multiline?,
      submits: submits?,
      enabled: enabled?,
      visible: visible?,
      stretch: stretch?
    }
  end

  #
  # Add the field to the window's view.
  #
  def make_view( window_view, parent )
    return window_view.add_field( parent, view_settings, self )
  end


  private

  #
  # Click the default button of the field's window, as Enter does.
  # Nothing if there isn't one, or it couldn't be clicked.
  #
  def click_default_button
    button = own_window&.default_button
    return unless button&.shown? && button.enabled? && button.panels_enabled?

    button.view.click
  end


  # ---------------------------------------------------------------------
  #    Object Documentation
  # ---------------------------------------------------------------------

  public

  #
  # Get the object's documentation data.
  #
  def self.doc_data
    {
      :name => KEYWORD,
      :shortcut => KEYWORD_SHORT,
      :description => 'A box to type text in, in a panel\'s elements. What is typed goes into value as it is typed.',
      :children => [
        '{value} (any simple type) — the value: shown in the field, and set to what is typed, converted by its type. Can be an alias to data elsewhere: the field shows the target, and typing changes the target.',
        '{multiline} (boolean) — several lines, where Enter is a new line. Missing means one line.',
        '{caption} (string) — its label in a form panel. Blank means its name, made readable (user_name is User name).',
        '{on_change} (script) — run when a person changes the value: typing, paste, cut, undo. Not when a script does.',
        '{on_submit} (script) — run when Enter is pressed. Not used in a multiline field.',
        '{on_gain_focus} (script) — run when the focus arrives.',
        '{on_lose_focus} (script) — run when the focus leaves (eg. check the value here). Not when the window closes.',
        '{enabled} (boolean) — can it be typed in? Missing means yes.',
        '{visible} (boolean) — shown or hidden; a hidden control takes no space. Missing means shown.',
        '{stretch} (boolean) — take the leftover space in its panel.'
      ],
      :messages => [
        'type {text} — Type in the field, as a person would: the text replaces what is there, and on_change runs once. For tests and scripts.',
        'press_enter — Press Enter in the field, as a person would: on_submit runs, or the default button is clicked, or a multiline field gets a new line at its end.',
        'focus — Move the focus to the field. As a form opens, do it in the window\'s on_shown: at on_open the field is not there yet.',
        'disable — Disable the field, so it can\'t be typed in (sets enabled).',
        'enable — Enable it again.',
        'hide — Hide it (sets visible).',
        'show — Show it again.'
      ],
      :errors => [
        "Could not type into {field}: its window isn't open. (Or press enter in, or focus.)",
        'Could not type into {field}: it is hidden. (It, or a panel it is in, is hidden.)',
        'Could not type into {field}: it is disabled. (It, or a panel it is in, is disabled.)',
        "Could not set the value of {field}: Object '{path}' was not found. (Its value is an alias that points to nothing.)",
        'A warning when what was typed does not suit the value\'s type (eg. letters in an integer), as for a put, but only once it is finished (see Notes).',
        'A warning for on_submit in a multiline field, when the window opens.'
      ],
      :notes => 'Enter without an on_submit clicks the window\'s default button (see the button object), if it has one. ' \
                'While the window is open, a change to value or enabled shows at once; multiline is read, and on_submit looked for, when it opens. ' \
                'While typing, the value follows, converted without a warning, and the text stays as typed (1. on the way to 1.5). ' \
                'The text is finished when the focus leaves, Enter is pressed, a button in the window is clicked, or the window closes: ' \
                'then text that does not suit the value\'s type is warned about, and the field shows the value it was made into (abc in a decimal becomes 0.0). ' \
                'In a vertical panel a field fills the width.',
      :examples => <<~EXAMPLES.strip
        user_name [field] :
          value [alias] : app.settings.user_name

        search [field] :
          value [string] :
          on_submit [script] :
            run books.search

        notes [field] :
          value [text] :
          multiline [bool] : true
          stretch [bool] : true
      EXAMPLES
    }
  end

end
