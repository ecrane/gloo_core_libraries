# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# A panel: [panel]. Holds controls (its elements) and lays them out.
# A window's controls are in its content panel; panels can nest.
#
# Basic for now: vertical layout only. The rest (other layouts,
# spacing, padding, alignment, a frame, stretch, hide and show, enable
# and disable) comes with the next slice.
#

class DesktopPanel < Gloo::Core::Obj

  KEYWORD = 'panel'.freeze
  KEYWORD_SHORT = 'panel'.freeze
  LAYOUT = 'layout'.freeze
  ELEMENTS = 'elements'.freeze
  VERTICAL = 'vertical'.freeze
  LAYOUTS = [ VERTICAL ].freeze

  NOT_A_LAYOUT_WARN = "%s: '%s' is not a layout; using vertical.".freeze
  NOT_A_CONTROL_WARN = '%s is not a control, so it is not shown.'.freeze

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
    fac.create_string LAYOUT, VERTICAL, self
    fac.create_can ELEMENTS, self
  end


  # ---------------------------------------------------------------------
  #    The view
  # ---------------------------------------------------------------------

  #
  # The layout: the layout child, or vertical. One that isn't known is
  # warned about and vertical is used.
  #
  def layout_value
    layout = find_child_value( LAYOUT ).to_s.strip
    return VERTICAL if layout.empty?
    return layout if LAYOUTS.include?( layout )

    @engine.warn format( NOT_A_LAYOUT_WARN, pn, layout )
    return VERTICAL
  end

  #
  # Add the panel and its elements to the window's view, inside the
  # parent (a panel's view, or nil for the window). Every control made
  # is added to built, so it can forget its view when the window closes.
  #
  def build_view( window_view, parent, built )
    view = window_view.add_panel( parent, layout: layout_value )
    elements = find_child( ELEMENTS )
    return unless elements

    elements.children.each do |control|
      unless control.respond_to?( :build_view )
        @engine.warn format( NOT_A_CONTROL_WARN, control.pn )
        next
      end

      control.build_view( window_view, view, built )
    end
  end

  #
  # A panel keeps no view: nothing to forget.
  #
  def forget_view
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
      :description => 'A panel of controls in a window, laid out in order. A window\'s controls are in its content panel; a panel can hold other panels.',
      :children => [
        '{layout} (string) — how the elements are laid out: vertical (top to bottom; the only layout for now). Missing means vertical.',
        '{elements} (container) — the controls, in order: labels, buttons, panels.'
      ],
      :errors => [
        "A warning for a layout that isn't known ({panel}: '{layout}' is not a layout; using vertical.)",
        'A warning for an element that is not a control ({element} is not a control, so it is not shown.)'
      ],
      :notes => 'More layouts, spacing, padding, alignment and the rest come in a later release of gloo-desktop.',
      :examples => <<~EXAMPLES.strip
        content [panel] :
          layout [string] : vertical
          elements [can] :
            greeting [label] :
              text [string] : Hello from gloo
            greet [button] :
              label [string] : Say hello
      EXAMPLES
    }
  end

end
