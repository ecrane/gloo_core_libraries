# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# A button: [button]. Clicked, it runs on_click. `tell greet to click`
# clicks it from a script (or a test) the same way.
#

class DesktopButton < Gloo::Core::Obj

  include DesktopScript

  KEYWORD = 'button'.freeze
  KEYWORD_SHORT = 'btn'.freeze
  LABEL = 'label'.freeze
  ON_CLICK = 'on_click'.freeze

  NOT_OPEN_ERR = "Could not click %s: its window isn't open.".freeze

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
    return super + %w[click]
  end

  #
  # Click the button, as a person would: on_click runs. An error if its
  # window isn't open.
  #
  def msg_click
    return @engine.err( format( NOT_OPEN_ERR, pn ) ) unless @view

    @view.click
  end


  # ---------------------------------------------------------------------
  #    The view
  # ---------------------------------------------------------------------

  #
  # Add the button to the window's view, inside the parent. A click
  # runs on_click.
  #
  def build_view( window_view, parent, built )
    @view = window_view.add_button( parent, label: label_value ) { run_desktop_script ON_CLICK }
    built << self
  end

  #
  # The window has closed: forget the view.
  #
  def forget_view
    @view = nil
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
        '{on_click} (script) — run when the button is clicked.'
      ],
      :messages => [
        'click — Click the button, as a person would: on_click runs. For tests, and scripts.'
      ],
      :errors => [
        "Could not click {button}: its window isn't open.",
        'An error in on_click is reported with where it happened, and the window carries on.'
      ],
      :examples => <<~EXAMPLES.strip
        greet [button] :
          label [string] : Say hello
          on_click [script] :
            show 'hello'
      EXAMPLES
    }
  end

end
