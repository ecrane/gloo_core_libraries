# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# A date picker: [date_picker]. A date to type in or pick from a
# calendar, kept in value (usually a [date]).
#
# The native picker on a Mac always holds a date, so no date has a
# checkbox in front of it (allow_blank, true unless it's false):
# unticked, the picker is hidden and the value is blank; ticking it sets
# today. With allow_blank false there's only the picker, always with a
# date: a blank value is set to today, as the window opens or when a
# script blanks it, so what's shown is what's stored. (on_change doesn't
# run: a person didn't change it.)
#
# A value that isn't a date shows as no date, with a warning, and is
# left alone until a person picks.
#
require 'date'

class DesktopDatePicker < Gloo::Core::Obj

  include DesktopScript
  include DesktopControl
  include DesktopErrors
  include DesktopInput

  KEYWORD = 'date_picker'.freeze
  KEYWORD_SHORT = 'datep'.freeze
  ALLOW_BLANK = 'allow_blank'.freeze

  # The settings followed while the window is open.
  FOLLOWED = [ VALUE, ENABLED ].freeze
  BOUND = VALUE

  NOT_A_DATE_WARN = "%s: '%s' is not a date, so no date is shown.".freeze
  CANNOT_PICK_ERR = "Could not pick '%s' in %s: it is not a date.".freeze
  CANNOT_BLANK_ERR = 'Could not pick no date in %s: allow_blank is false.'.freeze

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
  # Can it have no date? Yes, unless allow_blank is false.
  #
  def allow_blank?
    return find_child_value( ALLOW_BLANK ) != false
  end

  #
  # The value as a date, or nil if it's blank or isn't one.
  #
  def current_value
    return to_date( find_child_value( VALUE ) )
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
    create_value( '' )
  end


  # ---------------------------------------------------------------------
  #    Messages
  # ---------------------------------------------------------------------

  #
  # Get a list of message names that this object receives.
  #
  def self.messages
    return super + CONTROL_MESSAGES + INPUT_MESSAGES + %w[pick]
  end

  #
  # Pick a date, as a person would: on_change runs, unless it's picked
  # already. A blank one is no date (unticks the checkbox). An error if
  # it isn't a date, or is blank with allow_blank false.
  #
  def msg_pick
    return unless params_given?( 1 )

    value, ok = param_value( 0 )
    return unless ok
    return unless can_act?( 'pick in' )

    date = to_date( value )
    if value.to_s.strip.empty?
      return failed( format( CANNOT_BLANK_ERR, pn ) ) unless allow_blank?
    elsif date.nil?
      return failed( format( CANNOT_PICK_ERR, value, pn ) )
    end

    @view.pick( date )
  end


  # ---------------------------------------------------------------------
  #    The view
  # ---------------------------------------------------------------------

  #
  # As the window starts to open: set a blank value that must have a
  # date, and warn about one it can't show.
  #
  def prepare
    check_value
  end

  #
  # A setting changed while the window is open. A new value (not one
  # just picked) is checked, as it is when the window opens.
  #
  def setting_changed( name )
    super
    check_value if @view && !@entering && name == VALUE
  end

  #
  # The date picker's settings, as the backend wants them. date is nil
  # for no date.
  #
  def view_settings
    return {
      date: shown_value,
      allow_blank: allow_blank?,
      enabled: enabled?,
      visible: visible?,
      stretch: stretch?
    }
  end

  #
  # Add the date picker to the window's view.
  #
  def make_view( window_view, parent )
    return window_view.add_date_picker( parent, view_settings, self )
  end


  private

  #
  # A value as a date (with no time), or nil if it's blank or isn't one.
  #
  def to_date( value )
    return nil if value.to_s.strip.empty?
    return value.to_date if DtTools.is_dt_type?( value )

    time = @engine.without_warnings { @engine.converter.convert( value.to_s, 'Date', nil ) }
    return time&.to_date
  end

  #
  # What's put into the value for a date picked: gloo's date text, as a
  # script's put would use; blank for no date.
  #
  def stored( entered )
    return entered ? entered.strftime( Gloo::Objs::Date::DEFAULT_FORMAT ) : ''
  end

  #
  # Make the value child, when there isn't one: a date.
  #
  def create_value( entered )
    @engine.factory.create( { :name => VALUE, :type => Gloo::Objs::Date.typename, :value => entered, :parent => self } )
  end

  #
  # Set a blank value to today if it must have a date. Warn about one
  # that isn't a date.
  #
  def check_value
    text = find_child_value( VALUE ).to_s.strip
    if text.empty?
      default_to_today unless allow_blank?
    elsif current_value.nil?
      @engine.warn format( NOT_A_DATE_WARN, pn, text )
    end
  end

  #
  # Put today into the value (its target, for an alias). It's announced,
  # so the picker and anything else showing the value follow.
  #
  def default_to_today
    today = stored( ::Date.today )
    return create_value( today ) unless find_child( VALUE )

    find_child_resolve_alias( VALUE )&.set_value( today )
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
      :description => 'A date to type in or pick from a calendar, in a panel\'s elements.',
      :children => [
        '{value} (date) — the date, or blank for none. Can be an alias to data elsewhere: the picker shows the target, and picking changes the target.',
        '{allow_blank} (boolean) — can there be no date? Missing means yes: there is a checkbox in front of the picker, and unticked, the picker is hidden and the value is blank. Ticking it sets today. False: only the picker, always with a date; a blank value is set to today (see Notes).',
        '{caption} (string) — its label in a form panel. Blank means its name, made readable.',
        '{on_change} (script) — run when a person changes the date, or ticks or unticks it. Not when a script changes the value.',
        '{on_gain_focus} (script) — run when the focus arrives.',
        '{on_lose_focus} (script) — run when the focus leaves. Not when the window closes.',
        '{required} (boolean) — in a document: it cannot be saved while this is blank. Missing means no.',
        '{enabled} (boolean) — can it be used? Missing means yes.',
        '{visible} (boolean) — shown or hidden; a hidden control takes no space. Missing means shown.',
        '{stretch} (boolean) — take the leftover space in its panel.'
      ],
      :messages => [
        "pick {date} — Pick a date (eg. '2026.03.14', or 'today'), as a person would: on_change runs. '' picks no date. For tests and scripts.",
        'focus — Move the focus to it.',
        'disable — Disable it (sets enabled).',
        'enable — Enable it again.',
        'hide — Hide it (sets visible).',
        'show — Show it again.'
      ],
      :errors => [
        "Could not pick '{value}' in {date_picker}: it is not a date.",
        'Could not pick no date in {date_picker}: allow_blank is false.',
        "Could not pick in {date_picker}: its window isn't open. (Or focus.)",
        'Could not pick in {date_picker}: it is hidden. (It, or a panel it is in, is hidden.)',
        'Could not pick in {date_picker}: it is disabled. (It, or a panel it is in, is disabled.)',
        "Could not set the value of {date_picker}: Object '{path}' was not found. (Its value is an alias that points to nothing.)",
        "A warning for a value that is not a date ({date_picker}: '{value}' is not a date, so no date is shown.)"
      ],
      :notes => 'A date picked is stored as gloo writes dates (2026.03.14), with no time. ' \
                'While the window is open, a change to value or enabled shows at once; allow_blank is read when it opens. ' \
                'With allow_blank false, a blank value is set to today as the window opens, or if a script blanks it; on_change does not run. ' \
                'So if a missing date means something in your data, leave allow_blank on.',
      :examples => <<~EXAMPLES.strip
        last_read_at [date_picker] :
          caption [string] : Last read
          value [date] :

        due [date_picker] :
          value [alias] : task.due
          allow_blank [bool] : false
      EXAMPLES
    }
  end

end
