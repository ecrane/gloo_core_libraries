# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# A panel: [panel]. Holds controls (its elements) and lays them out.
# A window's controls are in its content panel; panels nest, as deep
# as needed (Design Q8).
#
# Settings on the panel, displayed things in its elements:
#   layout   vertical (top to bottom), horizontal (left to right), or
#            form (two columns: each control's label, then the control)
#   spacing  pixels between elements
#   padding  pixels around them, inside the panel
#   align    left, center or right: where elements sit across the panel
#   valign   top, center or bottom: and up and down
#   frame    a border, with an optional title
#   visible  shown or hidden (tell … to hide / show)
#   enabled  enabled or disabled, with everything in it
#            (tell … to enable / disable)
#   stretch  this panel takes the leftover space in its own panel
#

class DesktopPanel < Gloo::Core::Obj

  include DesktopControl

  KEYWORD = 'panel'.freeze
  KEYWORD_SHORT = 'panel'.freeze
  LAYOUT = 'layout'.freeze
  ELEMENTS = 'elements'.freeze
  SPACING = 'spacing'.freeze
  PADDING = 'padding'.freeze
  ALIGN = 'align'.freeze
  VALIGN = 'valign'.freeze
  FRAME = 'frame'.freeze
  TITLE = 'title'.freeze

  VERTICAL = 'vertical'.freeze
  HORIZONTAL = 'horizontal'.freeze
  FORM = 'form'.freeze
  LAYOUTS = [ VERTICAL, HORIZONTAL, FORM ].freeze
  ALIGNS = %w[left center right].freeze
  VALIGNS = %w[top center bottom].freeze

  DEFAULT_SPACING = 8
  # A window's content panel has room around it; a panel inside it
  # doesn't, so nested panels line up.
  DEFAULT_CONTENT_PADDING = 12
  DEFAULT_PADDING = 0

  # The settings followed while the window is open. The rest set up the
  # layout, so they're read when the window opens.
  FOLLOWED = [ ENABLED ].freeze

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

  #
  # Is this a window's content panel?
  #
  def content?
    return parent.is_a?( DesktopWindow )
  end

  #
  # Is it laid out as a form? Each element then has a label on the left:
  # its caption, or for an input control, its name made readable.
  #
  def form?
    return find_child_value( LAYOUT ).to_s.strip == FORM
  end

  #
  # Its label in a form, if it has a caption: marked if an input in it
  # has to be filled in.
  #
  def form_label
    label = super
    elements = find_child( ELEMENTS )
    return label unless label && elements

    marked = elements.children.any? { |c| c.is_a?( DesktopInput ) && c.marked? }
    return marked ? format( DesktopInput::REQUIRED_LABEL, label ) : label
  end

  #
  # A panel is more than a line tall.
  #
  def tall?
    return true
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
  #    Messages
  # ---------------------------------------------------------------------

  #
  # Get a list of message names that this object receives.
  #
  def self.messages
    return super + CONTROL_MESSAGES + %w[enable disable]
  end

  #
  # Enable the panel and everything in it.
  #
  def msg_enable
    put_setting ENABLED, true
  end

  #
  # Disable the panel and everything in it.
  #
  def msg_disable
    put_setting ENABLED, false
  end


  # ---------------------------------------------------------------------
  #    The view
  # ---------------------------------------------------------------------

  #
  # The panel's settings, as the backend wants them.
  #
  def view_settings
    return {
      layout: choice_setting( LAYOUT, LAYOUTS, VERTICAL ),
      spacing: pixels_setting( SPACING, DEFAULT_SPACING ),
      padding: pixels_setting( PADDING, content? ? DEFAULT_CONTENT_PADDING : DEFAULT_PADDING ),
      align: choice_setting( ALIGN, ALIGNS, 'left' ),
      valign: choice_setting( VALIGN, VALIGNS, 'top' ),
      frame: find_child_value( FRAME ) == true,
      title: find_child_value( TITLE ).to_s,
      visible: visible?,
      enabled: enabled?,
      stretch: stretch?
    }
  end

  #
  # Bind each control in the panel, and in the panels inside it, to its
  # document's data (DesktopBinding).
  #
  def bind_to_data
    super
    elements = find_child( ELEMENTS )
    elements&.children&.each { |control| control.bind_to_data if control.respond_to?( :bind_to_data ) }
  end

  #
  # As the window starts to open, before any view is built: prepare each
  # control in the panel, and in the panels inside it.
  #
  def prepare
    elements = find_child( ELEMENTS )
    return unless elements

    elements.children.each { |control| control.prepare if control.respond_to?( :prepare ) }
  end

  #
  # Add the panel and its elements to the window's view, inside the
  # parent. Every control made is added to built.
  #
  def build_view( window_view, parent, built )
    super
    elements = find_child( ELEMENTS )
    return unless elements

    elements.children.each do |control|
      unless control.respond_to?( :build_view )
        @engine.warn format( NOT_A_CONTROL_WARN, control.pn )
        next
      end

      control.build_view( window_view, @view, built )
    end
  end

  #
  # Add the panel itself to the window's view.
  #
  def make_view( window_view, parent )
    return window_view.add_panel( parent, view_settings )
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
      :description => 'A panel of controls in a window, laid out in order. A window\'s controls are in its content panel; panels nest, as deep as needed.',
      :children => [
        '{layout} (string) — vertical (top to bottom), horizontal (left to right), or form (labels on the left, controls on the right: see Notes). Missing means vertical.',
        "{spacing} (integer) — pixels between elements. Missing means #{DEFAULT_SPACING}.",
        "{padding} (integer) — pixels around the elements, inside the panel. Missing means #{DEFAULT_CONTENT_PADDING} for a window's content panel, #{DEFAULT_PADDING} for a panel inside it.",
        '{align} (string) — left, center or right: where the elements sit across the panel. Missing means left.',
        '{valign} (string) — top, center or bottom: where they sit up and down. Missing means top.',
        '{frame} (boolean) — a border around the panel. Missing means none.',
        '{title} (string) — a title on the frame.',
        '{visible} (boolean) — shown or hidden. Missing means shown.',
        '{enabled} (boolean) — enabled or disabled, with everything in it. Missing means enabled.',
        '{stretch} (boolean) — take the leftover space in the panel this one is in.',
        '{elements} (container) — the controls, in order: labels, buttons, images, links, fields, checkboxes, choices, date pickers, tables, panels.'
      ],
      :messages => [
        'hide — Hide the panel and what is in it (sets visible).',
        'show — Show it again.',
        'disable — Disable the panel and everything in it (sets enabled).',
        'enable — Enable it again.'
      ],
      :errors => [
        "A warning for a setting that isn't one of its choices ({panel}: '{value}' is not a layout (vertical, horizontal, form); using vertical.)",
        'A warning for an element that is not a control ({element} is not a control, so it is not shown.)'
      ],
      :notes => 'While the window is open, visible and enabled take effect at once; the other settings are read when the window opens. ' \
                'Any control in a panel\'s elements can have stretch. ' \
                'In a form, a field, checkbox, choice or date picker is labelled with its name, made readable (last_read_at is Last read at), or its caption. ' \
                'Any other element (a button, a panel of buttons, a label) has a label only if it has a caption; it sits in the right column. ' \
                'Fields and pickers in a form widen with the window. ' \
                'An input with required has a * after its label, while it is enabled; so has a panel with a caption and such an input in it. ' \
                'With valign center or bottom, elements too tall for the panel start at its top. ' \
                'align does not move the controls in a form. A change to a caption shows at once.',
      :examples => <<~EXAMPLES.strip
        content [panel] :
          layout [string] : vertical
          align [string] : center
          spacing [int] : 12
          padding [int] : 24
          elements [can] :
            greeting [label] :
              text [string] : Hello from gloo
            buttons [panel] :
              layout [string] : horizontal
              elements [can] :
                ok [button] :
                cancel [button] :

        details [panel] :
          layout [string] : form
          elements [can] :
            title [field] :
              value [string] :
            last_read_at [date_picker] :
              caption [string] : Last read
      EXAMPLES
    }
  end

end
