# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# A choice: [choice]. A drop-down for picking one from a short list.
#
#   options   the list: a container, each child's name shown and its
#             value stored (as in gloo-cli's [select]); or an alias to
#             one, or to an array, whose items are both shown and stored
#   value     the value of the option picked
#
# A value that isn't one of the options shows as nothing picked, with a
# warning, and is left alone until a person picks. A blank value shows
# as nothing picked too, with no warning.
#

class DesktopChoice < Gloo::Core::Obj

  include DesktopScript
  include DesktopControl
  include DesktopErrors
  include DesktopInput

  KEYWORD = 'choice'.freeze
  KEYWORD_SHORT = 'choice'.freeze
  OPTIONS = 'options'.freeze

  # The settings followed while the window is open.
  FOLLOWED = [ VALUE, ENABLED, OPTIONS ].freeze

  NOT_AN_OPTION_WARN = "%s: '%s' is not one of its options, so nothing is shown as picked.".freeze
  CANNOT_PICK_ERR = "Could not pick '%s' in %s: it is not one of its options.".freeze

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


  # ---------------------------------------------------------------------
  #    The options
  # ---------------------------------------------------------------------

  #
  # The options, in order: [ text shown, value stored ] for each. None if
  # options is missing or isn't found.
  #
  def option_list
    list = find_child( OPTIONS ) ? find_child_resolve_alias( OPTIONS ) : nil
    return [] unless list
    # An array's items have no names of their own.
    return list.children.map { |o| [ o.value.to_s, o.value.to_s ] } if list.is_a?( Gloo::Objs::Array )

    return list.children.map { |o| [ o.name.tr( '_', ' ' ), o.value.to_s ] }
  end

  #
  # The position of the option with the value, or nil.
  #
  def option_index( value )
    return option_list.index { |_text, stored| stored == value }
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
    return super + CONTROL_MESSAGES + INPUT_MESSAGES + %w[pick]
  end

  #
  # Pick the option with a value (the value stored, not the text shown),
  # as a person would: on_change runs, unless it's picked already. An
  # error if no option has that value.
  #
  def msg_pick
    return unless params_given?( 1 )

    value, ok = param_value( 0 )
    return unless ok
    return unless can_act?( 'pick in' )

    index = option_index( value.to_s )
    return failed( format( CANNOT_PICK_ERR, value, pn ) ) unless index

    @view.pick( index )
  end


  # ---------------------------------------------------------------------
  #    The view
  # ---------------------------------------------------------------------

  #
  # As the window starts to open: warn about a value that isn't one of
  # the options.
  #
  def prepare
    check_value
  end

  #
  # A setting changed while the window is open. A new value (not one
  # just picked), or new options, is checked.
  #
  def setting_changed( name )
    super
    check_value if @view && !@entering && [ VALUE, OPTIONS ].include?( name )
  end

  #
  # A person picked the option at a position.
  #
  def view_picked( index )
    option = option_list[ index ]
    view_entered( option.last ) if option
  end

  #
  # The choice's settings, as the backend wants them: the texts, and the
  # position of the one picked (nil for none).
  #
  def view_settings
    return {
      options: option_list.map( &:first ),
      picked: option_index( shown_value ),
      enabled: enabled?,
      visible: visible?,
      stretch: stretch?
    }
  end

  #
  # Add the choice to the window's view.
  #
  def make_view( window_view, parent )
    return window_view.add_choice( parent, view_settings, self )
  end


  private

  #
  # Warn if there's a value and it isn't one of the options.
  #
  def check_value
    value = current_value
    return if value.strip.empty? || option_index( value )

    @engine.warn format( NOT_AN_OPTION_WARN, pn, value )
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
      :description => 'A drop-down for picking one from a short list, in a panel\'s elements.',
      :children => [
        '{options} (container, or alias) — the list. Each child\'s name is the text shown (an underscore shows as a space), and its value is what is stored. ' \
          'Can be an alias to a container kept elsewhere, or to an array, whose items are both shown and stored.',
        '{value} (any simple type) — the value of the option picked. Can be an alias to data elsewhere: the choice shows the target, and picking changes the target.',
        '{caption} (string) — its label in a form panel. Blank means its name, made readable.',
        '{on_change} (script) — run when a person picks a different option. Not when a script changes the value.',
        '{on_gain_focus} (script) — run when the focus arrives.',
        '{on_lose_focus} (script) — run when the focus leaves. Not when the window closes.',
        '{enabled} (boolean) — can it be used? Missing means yes.',
        '{visible} (boolean) — shown or hidden; a hidden control takes no space. Missing means shown.',
        '{stretch} (boolean) — take the leftover space in its panel.'
      ],
      :messages => [
        'pick {value} — Pick the option with that value (the value stored, not the text shown), as a person would: on_change runs. For tests and scripts.',
        'focus — Move the focus to it.',
        'disable — Disable it (sets enabled).',
        'enable — Enable it again.',
        'hide — Hide it (sets visible).',
        'show — Show it again.'
      ],
      :errors => [
        "Could not pick '{value}' in {choice}: it is not one of its options.",
        "Could not pick in {choice}: its window isn't open. (Or focus.)",
        'Could not pick in {choice}: it is hidden. (It, or a panel it is in, is hidden.)',
        'Could not pick in {choice}: it is disabled. (It, or a panel it is in, is disabled.)',
        "Could not set the value of {choice}: Object '{path}' was not found. (Its value is an alias that points to nothing.)",
        "A warning for a value that is not one of the options ({choice}: '{value}' is not one of its options, so nothing is shown as picked.)"
      ],
      :notes => 'A value that is not one of the options shows as nothing picked, with a warning, and is left alone until a person picks. ' \
                'A blank value shows as nothing picked too, with no warning, unless an option\'s value is blank (None :). ' \
                'While the window is open, a change to value or enabled shows at once, as does pointing options at another list, or adding to an array it points to. ' \
                'On a Mac, a choice takes the focus only with Keyboard navigation on (System Settings, Keyboard).',
      :examples => <<~EXAMPLES.strip
        medium [choice] :
          value [string] : Book
          options [can] :
            Book : Book
            iBook : iBook
            Audio_book : audio

        color [choice] :
          value [alias] : app.settings.color
          options [alias] : app.colors
      EXAMPLES
    }
  end

end
