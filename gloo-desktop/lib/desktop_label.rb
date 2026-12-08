# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# A label: [label]. Text in a window.
#

class DesktopLabel < Gloo::Core::Obj

  KEYWORD = 'label'.freeze
  KEYWORD_SHORT = 'label'.freeze
  TEXT = 'text'.freeze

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
  # The label's text: the text child's value.
  #
  def text_value
    return find_child_value( TEXT ).to_s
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
    @engine.factory.create_string TEXT, '', self
  end


  # ---------------------------------------------------------------------
  #    The view
  # ---------------------------------------------------------------------

  #
  # Add the label to the window's view, inside the parent.
  #
  def build_view( window_view, parent, built )
    @view = window_view.add_label( parent, text: text_value )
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
      :description => 'A label: text in a window, in a panel\'s elements.',
      :children => [
        '{text} (string) — the text shown.'
      ],
      :notes => 'Changing text after the window opens does not change the label yet.',
      :examples => <<~EXAMPLES.strip
        greeting [label] :
          text [string] : Hello from gloo
      EXAMPLES
    }
  end

end
