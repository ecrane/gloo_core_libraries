# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# A picker: [picker]. For picking from a long list: a box showing what's
# picked, with a button that opens the list, with a search box above it.
#
#   options       the list, as a [choice] has it (DesktopOptions)
#   value         what's picked: the value of the option; with
#                 multiple, an [array] of them, in the order picked
#   multiple      can several be picked?
#   window        open the list in its own window, not as a sheet
#   separator     what goes between several in the box
#   one_per_line  show several each on its own line instead
#
# What a person does in the list is kept in a DesktopPickList until they
# finish; then it goes into the value all at once, and on_change runs.
# Cancelled, nothing changes.
#
# A value that isn't one of the options is still shown, with a warning,
# and stays until a person removes it.
#

class DesktopPicker < Gloo::Core::Obj

  include DesktopScript
  include DesktopControl
  include DesktopErrors
  include DesktopInput
  include DesktopOptions

  KEYWORD = 'picker'.freeze
  KEYWORD_SHORT = 'picker'.freeze
  MULTIPLE = 'multiple'.freeze
  WINDOW = 'window'.freeze
  SEPARATOR = 'separator'.freeze
  ONE_PER_LINE = 'one_per_line'.freeze
  DEFAULT_SEPARATOR = ', '.freeze
  QUOTED = /\A(['"])(.*)\1\z/m.freeze

  # The settings followed while the window is open.
  FOLLOWED = [ VALUE, ENABLED, OPTIONS, SEPARATOR ].freeze
  BOUND = VALUE

  NOT_AN_OPTION_WARN = "%s: '%s' is not one of its options.".freeze
  NEEDS_ARRAY_WARN = '%s: multiple needs an array for its value; only one can be picked.'.freeze
  ARRAY_WARN = '%s: its value is an array, so several can be picked; set multiple to true.'.freeze
  CANNOT_PICK_ERR = "Could not pick '%s' in %s: it is not one of its options.".freeze
  ONLY_ONE_ERR = 'Could not pick %d in %s: only one can be picked.'.freeze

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
  # Can several be picked? The value decides, as only an array can hold
  # them; without one, the multiple setting does.
  #
  def several?
    target = value_target
    return target ? target.is_a?( Gloo::Objs::Array ) : multiple_set?
  end

  #
  # Is each one picked shown on its own line?
  #
  def one_per_line?
    return find_child_value( ONE_PER_LINE ) == true
  end

  #
  # Shown on several lines, its label in a form is at its top.
  #
  def tall?
    return one_per_line?
  end

  #
  # What goes between several in the box. In quotes, it's what's inside
  # them, so it can start or end with a space (' - ').
  #
  def separator
    text = find_child_value( SEPARATOR ).to_s
    return DEFAULT_SEPARATOR if text.empty?

    quoted = QUOTED.match( text )
    return quoted ? quoted[ 2 ] : text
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
    @engine.factory.create_can OPTIONS, self
  end


  # ---------------------------------------------------------------------
  #    Messages
  # ---------------------------------------------------------------------

  #
  # Get a list of message names that this object receives.
  #
  def self.messages
    return super + CONTROL_MESSAGES + INPUT_MESSAGES + %w[pick open]
  end

  #
  # Pick options by their values (the value stored, not the text shown),
  # as a person would: they replace what was picked, and on_change runs
  # if that's different. One, unless several can be picked; '' picks
  # nothing. An error, and nothing changes, if one isn't an option.
  #
  def msg_pick
    return unless params_given?( 1 )

    values = values_to_pick
    return unless values
    return unless can_act?( 'pick in' )

    values = without_blanks( values )
    return failed( format( ONLY_ONE_ERR, values.size, pn ) ) if values.size > 1 && !several?

    wrong = values.find { |v| option_index( v ).nil? }
    return failed( format( CANNOT_PICK_ERR, wrong, pn ) ) if wrong

    @view.cancel_list
    enter_picked( values )
  end

  #
  # Open the list, as a person would.
  #
  def msg_open
    open_list if can_act?( 'open' )
  end


  # ---------------------------------------------------------------------
  #    The value
  # ---------------------------------------------------------------------

  #
  # What's picked: a list of the values, empty for none.
  #
  def current_value
    target = value_target
    return [] unless target

    values = target.is_a?( Gloo::Objs::Array ) ? target.children.map { |o| o.value.to_s } : [ target.value.to_s ]
    return without_blanks( values )
  end

  #
  # Nothing is ever half entered: it's picked all at once.
  #
  def finish_entry
  end

  #
  # A setting changed while the window is open. A new value (not one
  # just picked), or new options, is checked. An item changed in the
  # control's own array (value.0) is a change to the value.
  #
  def setting_changed( name )
    name = VALUE if name.start_with?( "#{VALUE}." )
    super
    check_value if @view && !@entering && [ VALUE, OPTIONS ].include?( name )
  end


  # ---------------------------------------------------------------------
  #    The view
  # ---------------------------------------------------------------------

  #
  # As the window starts to open: warn about a value that doesn't go
  # with multiple, or isn't one of the options.
  #
  def prepare
    check_multiple
    check_value
  end

  #
  # Open the list: a person clicked the button or the box, or pressed
  # Down in it. Nothing if it's open already. What's typed in the
  # window's other controls is finished first, as for any button.
  #
  def open_list
    return if @view.list_open?

    own_window&.finish_entries
    list = DesktopPickList.new( option_list, current_value, several? )
    @view.open_list( list, title: "Choose #{caption_text}", window: find_child_value( WINDOW ) == true )
  end

  #
  # The list has closed: with the values picked, or nil if it was
  # cancelled.
  #
  def view_finished( values )
    enter_picked( without_blanks( values ) ) if values
  end

  #
  # The picker's settings, as the backend wants them.
  #
  def view_settings
    return {
      text: picked_texts.join( one_per_line? ? "\n" : separator ),
      one_per_line: one_per_line?,
      enabled: enabled?,
      visible: visible?,
      stretch: stretch?
    }
  end

  #
  # Add the picker to the window's view.
  #
  def make_view( window_view, parent )
    return window_view.add_picker( parent, view_settings, self )
  end


  private

  #
  # The object holding what's picked: value, or its target. Nil if there
  # isn't one.
  #
  def value_target
    return find_child( VALUE ) ? find_child_resolve_alias( VALUE ) : nil
  end

  #
  # Is multiple set to true?
  #
  def multiple_set?
    return find_child_value( MULTIPLE ) == true
  end

  #
  # The values without blank ones: blank is nothing picked.
  #
  def without_blanks( values )
    return values.reject { |v| v.strip.empty? }
  end

  #
  # The values given to the pick message, or nil if one couldn't be
  # worked out (reported already).
  #
  def values_to_pick
    values = []
    param_groups.each_index do |i|
      value, ok = param_value( i )
      return nil unless ok

      values << value.to_s
    end
    return values.uniq
  end

  #
  # The text for each one picked: the option's, or the value itself if
  # it isn't an option. With none, that of an option whose value is
  # blank (None :), if there is one.
  #
  def picked_texts
    options = option_list
    values = current_value
    values = [ '' ] if values.empty? && !several?
    return values.map { |v| options.find { |_text, stored| stored == v }&.first || v }
  end

  #
  # Put what was picked into the value, and run on_change. Nothing if
  # it's what's picked already.
  #
  def enter_picked( values )
    return if values == current_value
    return unless store( values )

    @view&.update( view_settings )
    run_desktop_script ON_CHANGE
  end

  #
  # Store what was picked: in the array, or the one value. The changes
  # are announced as usual; the picker's own echo is skipped, as it's
  # shown once it's all in. False, with an error, if the value is an
  # alias that points to nothing.
  #
  def store( values )
    @entering = true
    make_value unless find_child( VALUE )
    target = value_target
    return failed( format( NO_TARGET_ERR, pn, no_target_reason( find_child( VALUE ) ) ) ) unless target

    if target.is_a?( Gloo::Objs::Array )
      store_items( target, values )
    else
      target.set_value( values.first.to_s )
    end
    return true
  ensure
    @entering = false
  end

  #
  # Replace an array's items with the values, announced once.
  #
  def store_items( array, values )
    array.changing_list do
      array.delete_children
      values.each do |v|
        params = { :name => array.child_count.to_s, :type => Gloo::Core::Factory::UNTYPED, :value => v, :parent => array }
        @engine.factory.create( params )
      end
    end
  end

  #
  # Make the value child, when there isn't one: an array for several,
  # or text.
  #
  def make_value
    return create_value( '' ) unless multiple_set?

    @engine.factory.create( { :name => VALUE, :type => Gloo::Objs::Array.typename, :value => nil, :parent => self } )
  end

  #
  # Warn if multiple and the kind of value don't agree.
  #
  def check_multiple
    target = value_target
    return unless target

    array = target.is_a?( Gloo::Objs::Array )
    @engine.warn format( NEEDS_ARRAY_WARN, pn ) if multiple_set? && !array
    @engine.warn format( ARRAY_WARN, pn ) if array && !multiple_set?
  end

  #
  # Warn about each value picked that isn't one of the options.
  #
  def check_value
    stored = option_list.map( &:last )
    ( current_value - stored ).each { |v| @engine.warn format( NOT_AN_OPTION_WARN, pn, v ) }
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
      :description => 'Picks one or several from a long list, in a panel\'s elements: a box showing what is picked, ' \
                      'and a Choose… button that opens the list, with a search box. For a short list, use a choice.',
      :children => [
        '{options} (container, or alias) — the list, as for a choice. Each child\'s name is the text shown (an underscore shows as a space), and its value is what is stored. ' \
          'Can be an alias to a container kept elsewhere, or to an array, whose items are both shown and stored.',
        '{value} (any simple type, or an array) — the value of the option picked; with multiple, an array of them, in the order picked. ' \
          'Can be an alias to data elsewhere: the picker shows the target, and picking changes the target.',
        '{multiple} (boolean) — can several be picked? Missing means one.',
        '{window} (boolean) — open the list in a window of its own. Missing means a sheet attached to the window. (Only a Mac has sheets; elsewhere it is always a window.)',
        '{separator} (string) — what goes between several in the box. Missing means a comma and a space. In quotes, it is what is inside them, so it can have spaces at its ends: \' - \'.',
        '{one_per_line} (boolean) — show each one picked on its own line, and not use separator. The box grows to six lines, then scrolls.',
        '{caption} (string) — its label in a form panel. Blank means its name, made readable.',
        '{on_change} (script) — run when a person picks something different: once, when the list closes. Not when a script changes the value.',
        '{on_gain_focus} (script) — run when the focus arrives.',
        '{on_lose_focus} (script) — run when the focus leaves. Not when its list opens, or the window closes.',
        '{required} (boolean) — in a document: it cannot be saved while this is blank. Missing means no.',
        '{enabled} (boolean) — can it be used? Missing means yes.',
        '{visible} (boolean) — shown or hidden; a hidden control takes no space. Missing means shown.',
        '{stretch} (boolean) — take the leftover space in its panel.'
      ],
      :messages => [
        'pick {value} … — Pick the options with these values (the values stored, not the texts shown), as a person would: they replace what was picked, and on_change runs. ' \
          'Several only with multiple: pick \'a\' \'b\'. pick \'\' picks nothing. For tests and scripts.',
        'open — Open the list, as clicking Choose… does. The script carries on; on_change runs when a person has picked.',
        'focus — Move the focus to it.',
        'disable — Disable it (sets enabled).',
        'enable — Enable it again.',
        'hide — Hide it (sets visible).',
        'show — Show it again.'
      ],
      :errors => [
        "Could not pick '{value}' in {picker}: it is not one of its options. (Nothing changes.)",
        'Could not pick {count} in {picker}: only one can be picked.',
        "Could not pick in {picker}: its window isn't open. (Or open, or focus.)",
        'Could not pick in {picker}: it is hidden. (It, or a panel it is in, is hidden.)',
        'Could not pick in {picker}: it is disabled. (It, or a panel it is in, is disabled.)',
        "Could not set the value of {picker}: Object '{path}' was not found. (Its value is an alias that points to nothing.)",
        "A warning for a value that is not one of the options ({picker}: '{value}' is not one of its options.)",
        'A warning, as the window opens, for multiple with a value that is not an array (only one can be picked), or an array without multiple (several can).'
      ],
      :notes => 'To open the list, click the box or the button, or press Down in the box. Type to search anywhere in the text; Down and Up move the highlight. ' \
                'Picking one: Enter or a double-click picks it and closes the list; Clear picks nothing. ' \
                'Picking several: Enter or a double-click ticks or unticks, and OK or Cmd+Return finishes; those already picked are at the top. ' \
                'Esc or Cancel changes nothing. The window can\'t be used while the list is open, but the app runs on. ' \
                'A value that is not one of the options is still shown, and is at the top of the list, so it stays until a person removes it. ' \
                'While the window is open, a change to value, separator or enabled shows at once, but not a put into one item of an array that value is an alias to; one_per_line is read when it opens.',
      :examples => <<~EXAMPLES.strip
        book [picker] :
          value [string] :
          options [alias] : books.titles

        author [picker] :
          multiple [bool] : true
          value [array] :
          options [alias] : authors.names
          separator [string] : ' - '
      EXAMPLES
    }
  end

end
