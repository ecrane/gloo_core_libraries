# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# What every control for entering data shares ([field], [checkbox],
# [choice], [date_picker], [picker]). Included in the control's class, along with
# DesktopControl, DesktopScript and DesktopErrors.
#
# The value: what a person enters goes into the control's value at
# once, converted by its type, or through an alias to its target. The
# change is announced as usual, so anything else showing the value
# follows. Only the control it came from skips the echo, so what was
# typed stays as typed (1. in a decimal field isn't rewritten as 1.0).
# It stays as typed until the value changes some other way, or it's
# finished.
#
# Finished (finish_entry): the focus leaves, Enter, a button in the
# window clicked (on a Mac that doesn't take the focus), or the window
# closing. Half-typed text often doesn't suit the value's type (- on the
# way to -5), so it's converted without a warning as it's typed. Once
# finished, text that still doesn't suit it is warned about, and the
# control shows the value it was made into.
#
# The events: on_change (a person changed the value; not a script),
# on_gain_focus and on_lose_focus. wx can send a focus event more than
# once for one move, so repeats are dropped.
#
# Its messages act as a person would (type, focus…), so they need the
# window open and the control shown and enabled (can_act?).
#

module DesktopInput

  VALUE = 'value'.freeze
  REQUIRED = 'required'.freeze
  REQUIRED_TEXT = '%s is required.'.freeze
  # A required input's label in a form.
  REQUIRED_LABEL = '%s *'.freeze
  ON_CHANGE = 'on_change'.freeze
  ON_GAIN_FOCUS = 'on_gain_focus'.freeze
  ON_LOSE_FOCUS = 'on_lose_focus'.freeze

  # The messages every input control receives.
  INPUT_MESSAGES = %w[focus enable disable].freeze

  ACT_NOT_OPEN_ERR = "Could not %s %s: its window isn't open.".freeze
  ACT_HIDDEN_ERR = 'Could not %s %s: it is hidden.'.freeze
  ACT_DISABLED_ERR = 'Could not %s %s: it is disabled.'.freeze
  NO_TARGET_ERR = 'Could not set the value of %s: %s'.freeze
  NO_ALIAS_TARGET = 'its value points to nothing.'.freeze

  # ---------------------------------------------------------------------
  #    Messages
  # ---------------------------------------------------------------------

  #
  # Move the focus to the control, as a person would.
  #
  def msg_focus
    @view.focus if can_act?( 'focus' )
  end

  #
  # Enable the control.
  #
  def msg_enable
    put_setting DesktopControl::ENABLED, true
  end

  #
  # Disable the control: nothing can be entered.
  #
  def msg_disable
    put_setting DesktopControl::ENABLED, false
  end


  # ---------------------------------------------------------------------
  #    The value
  # ---------------------------------------------------------------------

  #
  # The value (its own, or its target's), as the control shows it: text,
  # unless the control's class says otherwise.
  #
  def current_value
    return find_child_value( VALUE ).to_s
  end

  #
  # The words that go with the control: its caption, or its name made
  # readable (last_read_at is Last read at).
  #
  def caption_text
    caption = find_child_value( DesktopControl::CAPTION ).to_s
    return caption unless caption.empty?

    words = name.tr( '_', ' ' ).strip
    return words.sub( /\A./, &:upcase )
  end

  #
  # Its label in a form panel: always one (see caption_text), marked if
  # it has to be filled in.
  #
  def form_label
    return marked? ? format( REQUIRED_LABEL, caption_text ) : caption_text
  end

  #
  # Is its label marked as required? Not while it's disabled, as nobody
  # can fill it in.
  #
  def marked?
    return required? && enabled?
  end

  #
  # An input also follows required, for its label's mark.
  #
  def followed_settings
    return super + [ REQUIRED ]
  end

  #
  # Must it have a value for its document to be saved? Only if required
  # is true.
  #
  def required?
    return find_child_value( REQUIRED ) == true
  end

  #
  # Is it required, and blank? Not while it's hidden: it couldn't be
  # filled in.
  #
  def missing?
    return false unless required? && shown?

    value = current_value
    return value.is_a?( Array ) ? value.empty? : value.to_s.strip.empty?
  end

  #
  # What to say when it's missing.
  #
  def missing_text
    return format( REQUIRED_TEXT, caption_text )
  end

  #
  # What the control shows: what a person entered, for as long as the
  # value is what that made it; otherwise the value.
  #
  def shown_value
    return @entered.nil? ? current_value : @entered
  end

  #
  # A setting changed while the window is open. The value, changed by
  # what was just entered here, isn't shown again. Changed any other
  # way, it replaces what was entered.
  #
  def setting_changed( name )
    if name == VALUE
      return if @entering

      @entered = nil
    end
    super
    # In a panel with a label of its own, the mark is on that.
    panel = parent&.parent
    panel.relabel if panel.is_a?( DesktopPanel ) && name != VALUE
  end

  #
  # The window has closed: forget the view, the focus, and what was
  # entered.
  #
  def forget_view
    super
    @entered = nil
    @focused = false
  end


  # ---------------------------------------------------------------------
  #    Called by the view
  # ---------------------------------------------------------------------

  #
  # A person entered something: it goes into the value, and on_change
  # runs. Nothing if it's what's shown already.
  #
  def view_entered( entered )
    return if entered == shown_value

    run_desktop_script ON_CHANGE if set_entered( entered )
  end

  #
  # The person has finished entering: if the value isn't just what they
  # entered, put it in again, now with any warning (abc isn't a number),
  # and show the value it made.
  #
  def finish_entry
    return if @entered.nil? || @entered == current_value

    target = find_child_resolve_alias( VALUE )
    return unless target

    @entering = true
    target.set_value( stored( @entered ) )
    @entered = nil
    @view&.update( view_settings )
  ensure
    @entering = false
  end

  #
  # The focus arrived: on_gain_focus runs, once.
  #
  def view_focused
    return if @focused

    @focused = true
    run_desktop_script ON_GAIN_FOCUS
  end

  #
  # The focus left: what was entered is finished, and on_lose_focus
  # runs, once.
  #
  def view_blurred
    return unless @focused

    @focused = false
    finish_entry
    run_desktop_script ON_LOSE_FOCUS
  end

  #
  # Click the default button of the control's window, as Enter does.
  # Nothing if there isn't one, or it couldn't be clicked.
  #
  def click_default_button
    button = own_window&.default_button
    return unless button&.shown? && button.enabled? && button.panels_enabled?

    button.view.click
  end


  private

  #
  # Put what was entered into the value (its target, for an alias), as
  # a put does, but with no warning yet if it doesn't suit the type (see
  # finish_entry). The control's own echo is skipped. False, with an error,
  # if the alias points to nothing.
  #
  def set_entered( entered )
    @entered = entered
    @entering = true
    link = find_child( VALUE )
    unless link
      create_value( stored( entered ) )
      return true
    end

    target = find_child_resolve_alias( VALUE )
    return failed( format( NO_TARGET_ERR, pn, no_target_reason( link ) ) ) unless target

    @engine.without_warnings { target.set_value( stored( entered ) ) }
    return true
  ensure
    @entering = false
  end

  #
  # What's put into the value for what was entered: the same, unless the
  # control's class says otherwise.
  #
  def stored( entered )
    return entered
  end

  #
  # Make the value child, when there isn't one: text, unless the
  # control's class says otherwise.
  #
  def create_value( entered )
    @engine.factory.create_string VALUE, entered, self
  end

  #
  # Why the value's alias has no target: blank, or not found.
  #
  def no_target_reason( link )
    path = link.value.to_s.strip
    return path.empty? ? NO_ALIAS_TARGET : Gloo::Core::NotFound.object( path )
  end

  #
  # Can a message act on the control as a person would? Its window is
  # open, and it's shown and enabled. If not, an error; action says
  # what couldn't be done (eg. type into).
  #
  def can_act?( action )
    return failed( format( ACT_NOT_OPEN_ERR, action, pn ) ) unless @view
    return failed( format( ACT_HIDDEN_ERR, action, pn ) ) unless shown?
    return failed( format( ACT_DISABLED_ERR, action, pn ) ) unless enabled? && panels_enabled?

    return true
  end

end
