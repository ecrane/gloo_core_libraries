# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# A checkbox: [checkbox]. A box to tick, with its text beside it: its
# caption, or its name made readable. Ticked, its value is true.
#

class DesktopCheckbox < Gloo::Core::Obj

  include DesktopScript
  include DesktopControl
  include DesktopErrors
  include DesktopInput

  KEYWORD = 'checkbox'.freeze
  KEYWORD_SHORT = 'chk'.freeze

  # The settings followed while the window is open.
  FOLLOWED = [ VALUE, ENABLED ].freeze
  BOUND = VALUE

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
  # Is it ticked? The value as true or false; a blank one is false.
  #
  def current_value
    return Gloo::Objs::Boolean.coerse_to_bool( find_child_value( VALUE ) ) == true
  end


  #
  # A checkbox always has an answer, so it's never required.
  #
  def required?
    return false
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
    @engine.factory.create_bool VALUE, false, self
  end


  # ---------------------------------------------------------------------
  #    Messages
  # ---------------------------------------------------------------------

  #
  # Get a list of message names that this object receives.
  #
  def self.messages
    return super + CONTROL_MESSAGES + INPUT_MESSAGES + %w[click]
  end

  #
  # Click the checkbox, as a person would: it's ticked, or unticked, and
  # on_change runs.
  #
  def msg_click
    @view.click if can_act?( 'click' )
  end


  # ---------------------------------------------------------------------
  #    The view
  # ---------------------------------------------------------------------

  #
  # The checkbox's settings, as the backend wants them.
  #
  def view_settings
    return {
      # In a form, its text is the label on the left.
      text: in_form? ? '' : caption_text,
      checked: shown_value,
      enabled: enabled?,
      visible: visible?,
      stretch: stretch?
    }
  end

  #
  # Add the checkbox to the window's view.
  #
  def make_view( window_view, parent )
    return window_view.add_checkbox( parent, view_settings, self )
  end


  private

  #
  # Make the value child, when there isn't one: a boolean.
  #
  def create_value( entered )
    @engine.factory.create_bool VALUE, entered, self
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
      :description => 'A box to tick, in a panel\'s elements, with its text beside it. Ticked, value is true.',
      :children => [
        '{value} (boolean) — ticked (true) or not. Can be an alias to data elsewhere: the checkbox shows the target, and clicking changes the target.',
        '{caption} (string) — the text beside it. Blank means its name, made readable (is_favorite is Is favorite). In a form panel it is the label on the left instead.',
        '{on_change} (script) — run when a person ticks or unticks it. Not when a script changes the value.',
        '{on_gain_focus} (script) — run when the focus arrives.',
        '{on_lose_focus} (script) — run when the focus leaves. Not when the window closes.',
        '{enabled} (boolean) — can it be clicked? Missing means yes.',
        '{visible} (boolean) — shown or hidden; a hidden control takes no space. Missing means shown.',
        '{stretch} (boolean) — take the leftover space in its panel.'
      ],
      :messages => [
        'click — Click it, as a person would: it is ticked or unticked, and on_change runs. For tests and scripts.',
        'focus — Move the focus to it.',
        'disable — Disable it, so it can\'t be clicked (sets enabled).',
        'enable — Enable it again.',
        'hide — Hide it (sets visible).',
        'show — Show it again.'
      ],
      :errors => [
        "Could not click {checkbox}: its window isn't open. (Or focus.)",
        'Could not click {checkbox}: it is hidden. (It, or a panel it is in, is hidden.)',
        'Could not click {checkbox}: it is disabled. (It, or a panel it is in, is disabled.)',
        "Could not set the value of {checkbox}: Object '{path}' was not found. (Its value is an alias that points to nothing.)"
      ],
      :notes => 'While the window is open, a change to value, caption or enabled shows at once. ' \
                'To set it from a script, put true or false into its value; click changes it to the other one. ' \
                'On a Mac, a checkbox takes the focus only with Keyboard navigation on (System Settings, Keyboard).',
      :examples => <<~EXAMPLES.strip
        favorite [checkbox] :
          value [bool] : true

        backups [checkbox] :
          caption [string] : Back up every day
          value [alias] : app.settings.backups
          on_change [script] :
            run app.save_settings
      EXAMPLES
    }
  end

end
